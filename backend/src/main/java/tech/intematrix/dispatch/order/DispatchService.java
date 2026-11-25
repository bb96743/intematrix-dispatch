package tech.intematrix.dispatch.order;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tech.intematrix.dispatch.common.BizException;
import tech.intematrix.dispatch.common.ErrorCode;
import tech.intematrix.dispatch.order.dto.AssignRequest;
import tech.intematrix.dispatch.order.dto.DispatchCandidate;
import tech.intematrix.dispatch.order.entity.OrderAssignment;
import tech.intematrix.dispatch.order.entity.WorkOrder;
import tech.intematrix.dispatch.order.mapper.OrderAssignmentMapper;
import tech.intematrix.dispatch.system.ConfigService;
import tech.intematrix.dispatch.tech.entity.Technician;
import tech.intematrix.dispatch.tech.entity.TechnicianSkill;
import tech.intematrix.dispatch.tech.mapper.TechnicianMapper;
import tech.intematrix.dispatch.tech.mapper.TechnicianSkillMapper;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;

/**
 * 派工：智能推荐 + 指派 + 改派（全部留痕）。
 * 打分权重可配：区域 30 / 技能 25 / 负载 20 / 评分 15 / 距离 10。
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class DispatchService {

    private final OrderService orderService;
    private final TechnicianMapper technicianMapper;
    private final TechnicianSkillMapper skillMapper;
    private final OrderAssignmentMapper assignmentMapper;
    private final ConfigService configService;

    /** 产品 + 服务 → 需要的技能编码 */
    public static String requiredSkill(String productType, String serviceType) {
        boolean install = serviceType != null && serviceType.contains("安装");
        boolean water = productType != null && productType.contains("净水");
        if (water) {
            return install ? "WATER_PURIFIER_INSTALL" : "WATER_PURIFIER_REPAIR";
        }
        return install ? "APPLIANCE_INSTALL" : "APPLIANCE_REPAIR";
    }

    // ------------------------------------------------------------ 推荐

    public List<DispatchCandidate> recommend(Long orderId) {
        WorkOrder order = orderService.getOrThrow(orderId);
        String status = order.getStatus();
        if (!OrderStatus.WAIT_DISPATCH.name().equals(status) && !OrderStatus.DISPATCHED.name().equals(status)) {
            throw new BizException(ErrorCode.OPERATION_DENIED, "当前工单状态不需要派工");
        }

        String needSkill = requiredSkill(order.getProductType(), order.getServiceType());

        List<Technician> all = technicianMapper.selectList(
                new LambdaQueryWrapper<Technician>().eq(Technician::getOnDuty, 1));
        List<Technician> sameCity = all.stream()
                .filter(t -> order.getCity() != null && order.getCity().equals(t.getCity()))
                .toList();
        List<Technician> pool = sameCity.isEmpty() ? all : sameCity;
        if (pool.isEmpty()) {
            return List.of();
        }

        Map<Long, Set<String>> skillMap = loadSkills(pool.stream().map(Technician::getId).toList());

        double wRegion = configService.getDouble("dispatch.weight.region", 30);
        double wSkill = configService.getDouble("dispatch.weight.skill", 25);
        double wLoad = configService.getDouble("dispatch.weight.load", 20);
        double wScore = configService.getDouble("dispatch.weight.score", 15);
        double wDistance = configService.getDouble("dispatch.weight.distance", 10);
        double totalWeight = wRegion + wSkill + wLoad + wScore + wDistance;
        int topN = configService.getInt("dispatch.recommend_size", 3);

        List<DispatchCandidate> candidates = new ArrayList<>();
        for (Technician t : pool) {
            Set<String> skills = skillMap.getOrDefault(t.getId(), Set.of());
            // 硬过滤：技能不匹配不推荐，避免派错人
            if (!skills.contains(needSkill)) {
                continue;
            }

            double region = order.getCity() != null && order.getCity().equals(t.getCity())
                    ? (order.getDistrict() != null && order.getDistrict().equals(t.getDistrict()) ? 100 : 60)
                    : 0;
            double skill = 100;
            double load = Math.max(0, 100 - 20.0 * (t.getCurrentOrders() == null ? 0 : t.getCurrentOrders()));
            double rating = t.getScore() == null ? 60 : Math.min(100, t.getScore().doubleValue() * 20);

            Double distanceKm = distanceKm(t, order);
            double distance = distanceKm == null ? 50 : Math.max(0, 100 - distanceKm * 2);

            double total = (region * wRegion + skill * wSkill + load * wLoad + rating * wScore + distance * wDistance)
                    / totalWeight;

            DispatchCandidate c = new DispatchCandidate();
            c.setTechnicianId(t.getId());
            c.setTechNo(t.getTechNo());
            c.setName(t.getName());
            c.setPhone(t.getPhone());
            c.setCity(t.getCity());
            c.setDistrict(t.getDistrict());
            c.setCurrentOrders(t.getCurrentOrders());
            c.setScoreValue(t.getScore());
            c.setTotalScore(bd(total));
            c.setRegionScore(bd(region));
            c.setSkillScore(bd(skill));
            c.setLoadScore(bd(load));
            c.setRatingScore(bd(rating));
            c.setDistanceScore(bd(distance));
            c.setDistanceKm(distanceKm == null ? null : Math.round(distanceKm * 10) / 10.0);
            c.setReasons(buildReasons(t, order, distanceKm));
            candidates.add(c);
        }

        return candidates.stream()
                .sorted(Comparator.comparing(DispatchCandidate::getTotalScore).reversed())
                .limit(topN)
                .toList();
    }

    private List<String> buildReasons(Technician t, WorkOrder order, Double distanceKm) {
        List<String> reasons = new ArrayList<>();
        if (order.getDistrict() != null && order.getDistrict().equals(t.getDistrict())) {
            reasons.add("同区 " + t.getDistrict());
        } else if (order.getCity() != null && order.getCity().equals(t.getCity())) {
            reasons.add("同城 " + t.getCity());
        } else {
            reasons.add("跨城支援");
        }
        reasons.add("技能匹配");
        reasons.add("在手 " + (t.getCurrentOrders() == null ? 0 : t.getCurrentOrders()) + " 单");
        if (distanceKm != null) {
            reasons.add("距 " + (Math.round(distanceKm * 10) / 10.0) + " km");
        }
        if (t.getScore() != null) {
            reasons.add("评分 " + t.getScore());
        }
        return reasons;
    }

    // ------------------------------------------------------------ 指派 / 改派

    @Transactional
    public void assign(Long orderId, AssignRequest req, Long operatorId, String operatorName) {
        WorkOrder order = orderService.getOrThrow(orderId);
        if (!OrderStatus.WAIT_DISPATCH.name().equals(order.getStatus())) {
            throw new BizException(ErrorCode.STATUS_TRANSITION_ILLEGAL,
                    "工单当前状态为「" + OrderStatus.of(order.getStatus()).getLabel() + "」，如需换人请使用改派");
        }
        Technician tech = requireOnDutyTech(req.getTechnicianId());
        assertSkill(order, tech);

        WorkOrder patch = new WorkOrder();
        patch.setId(orderId);
        patch.setTechnicianId(tech.getId());
        patch.setDispatchCount(0);
        orderService.updatePatch(patch);

        boolean auto = "AUTO".equalsIgnoreCase(req.getAssignType());
        orderService.transit(order, OrderStatus.DISPATCHED, operatorId, operatorName, "ADMIN",
                (auto ? "智能推荐派单：" : "手动指派：") + tech.getName());

        technicianMapper.changeLoad(tech.getId(), 1);
        writeAssignment(orderId, auto ? "AUTO" : "MANUAL", null, tech.getId(), req.getScore(), null,
                operatorId, operatorName);
    }

    @Transactional
    public void reassign(Long orderId, AssignRequest req, Long operatorId, String operatorName) {
        WorkOrder order = orderService.getOrThrow(orderId);
        if (!OrderService.hasText(req.getReason())) {
            throw new BizException(ErrorCode.PARAM_INVALID, "改派必须填写原因");
        }
        String status = order.getStatus();
        if (!OrderStatus.DISPATCHED.name().equals(status) && !OrderStatus.ACCEPTED.name().equals(status)) {
            throw new BizException(ErrorCode.STATUS_TRANSITION_ILLEGAL,
                    "只有「已派」「已接单」的工单可以改派，当前为「" + OrderStatus.of(status).getLabel() + "」");
        }
        Technician newTech = requireOnDutyTech(req.getTechnicianId());
        if (newTech.getId().equals(order.getTechnicianId())) {
            throw new BizException(ErrorCode.PARAM_INVALID, "改派目标与原师傅相同，无需改派");
        }
        Long oldTechId = order.getTechnicianId();
        String oldTechName = oldTechId == null ? "未指派" : technicianName(oldTechId);

        // 已接单的工单先释放回待派，再派给新师傅：两条日志都留痕，责任链清楚
        if (OrderStatus.ACCEPTED.name().equals(status)) {
            orderService.transit(order, OrderStatus.WAIT_DISPATCH, operatorId, operatorName, "ADMIN",
                    "改派释放：原师傅 " + oldTechName + "，原因：" + req.getReason());
            orderService.transit(order, OrderStatus.DISPATCHED, operatorId, operatorName, "ADMIN",
                    "改派给：" + newTech.getName() + "，原因：" + req.getReason());
        } else {
            // 已派状态下换人，状态不变，只记事件（不进状态机，避免 DISPATCHED→DISPATCHED 非法）
            orderService.logEvent(order, operatorId, operatorName, "ADMIN",
                    "改派：由 " + oldTechName + " 改为 " + newTech.getName() + "，原因：" + req.getReason());
        }

        WorkOrder patch = new WorkOrder();
        patch.setId(orderId);
        patch.setTechnicianId(newTech.getId());
        patch.setDispatchCount((order.getDispatchCount() == null ? 0 : order.getDispatchCount()) + 1);
        orderService.updatePatch(patch);

        if (oldTechId != null) {
            technicianMapper.changeLoad(oldTechId, -1);
        }
        technicianMapper.changeLoad(newTech.getId(), 1);

        writeAssignment(orderId, "REASSIGN", oldTechId, newTech.getId(), req.getScore(),
                req.getReason(), operatorId, operatorName);
    }

    // ------------------------------------------------------------ 内部

    private void assertSkill(WorkOrder order, Technician tech) {
        String needSkill = requiredSkill(order.getProductType(), order.getServiceType());
        Set<String> skills = loadSkills(List.of(tech.getId())).getOrDefault(tech.getId(), Set.of());
        if (!skills.contains(needSkill)) {
            throw new BizException(ErrorCode.OPERATION_DENIED,
                    "师傅「" + tech.getName() + "」不具备该工单所需技能，请选择其他师傅");
        }
    }

    private Technician requireOnDutyTech(Long techId) {
        Technician tech = technicianMapper.selectById(techId);
        if (tech == null) {
            throw new BizException(ErrorCode.NOT_FOUND, "师傅不存在");
        }
        if (tech.getOnDuty() == null || tech.getOnDuty() != 1) {
            throw new BizException(ErrorCode.OPERATION_DENIED, "师傅「" + tech.getName() + "」当前不在岗");
        }
        return tech;
    }

    private String technicianName(Long id) {
        Technician t = technicianMapper.selectById(id);
        return t == null ? String.valueOf(id) : t.getName();
    }

    private void writeAssignment(Long orderId, String type, Long fromTech, Long toTech, BigDecimal score,
                                 String reason, Long operatorId, String operatorName) {
        OrderAssignment a = new OrderAssignment();
        a.setOrderId(orderId);
        a.setAssignType(type);
        a.setFromTechId(fromTech);
        a.setToTechId(toTech);
        a.setScore(score);
        a.setReason(reason);
        a.setOperatorId(operatorId);
        a.setOperatorName(operatorName);
        a.setCreatedAt(LocalDateTime.now());
        assignmentMapper.insert(a);
    }

    private Map<Long, Set<String>> loadSkills(List<Long> techIds) {
        if (techIds.isEmpty()) {
            return Map.of();
        }
        Map<Long, Set<String>> map = new HashMap<>();
        for (TechnicianSkill s : skillMapper.listByTechIds(techIds)) {
            map.computeIfAbsent(s.getTechnicianId(), k -> new HashSet<>()).add(s.getSkillCode());
        }
        return map;
    }

    private Double distanceKm(Technician t, WorkOrder order) {
        if (t.getLastLng() == null || t.getLastLat() == null
                || order.getLng() == null || order.getLat() == null) {
            return null;
        }
        double lat1 = Math.toRadians(t.getLastLat().doubleValue());
        double lat2 = Math.toRadians(order.getLat().doubleValue());
        double dLat = lat2 - lat1;
        double dLng = Math.toRadians(order.getLng().doubleValue() - t.getLastLng().doubleValue());
        double a = Math.pow(Math.sin(dLat / 2), 2)
                + Math.cos(lat1) * Math.cos(lat2) * Math.pow(Math.sin(dLng / 2), 2);
        return 6371.0 * 2 * Math.asin(Math.sqrt(a));
    }

    private BigDecimal bd(double v) {
        return BigDecimal.valueOf(v).setScale(2, RoundingMode.HALF_UP);
    }

    public List<OrderAssignment> history(Long orderId) {
        return assignmentMapper.listByOrder(orderId);
    }

    public List<Technician> onDutyTechnicians(String city) {
        return technicianMapper.selectList(new LambdaQueryWrapper<Technician>()
                .eq(Technician::getOnDuty, 1)
                .eq(OrderService.hasText(city), Technician::getCity, city)
                .orderByAsc(Technician::getCity, Technician::getDistrict));
    }
}
