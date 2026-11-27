package tech.intematrix.dispatch.settlement;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tech.intematrix.dispatch.common.BizException;
import tech.intematrix.dispatch.common.ErrorCode;
import tech.intematrix.dispatch.common.PageResult;
import tech.intematrix.dispatch.order.OrderStatus;
import tech.intematrix.dispatch.order.entity.WorkOrder;
import tech.intematrix.dispatch.order.mapper.WorkOrderMapper;
import tech.intematrix.dispatch.security.LoginUser;
import tech.intematrix.dispatch.settlement.dto.AdjustRequest;
import tech.intematrix.dispatch.settlement.dto.DisputeRequest;
import tech.intematrix.dispatch.settlement.dto.GenerateRequest;
import tech.intematrix.dispatch.settlement.dto.GenerateResultVO;
import tech.intematrix.dispatch.settlement.dto.PreviewVO;
import tech.intematrix.dispatch.settlement.dto.RejectRequest;
import tech.intematrix.dispatch.settlement.dto.SettlementDetailVO;
import tech.intematrix.dispatch.settlement.dto.SettlementItemVO;
import tech.intematrix.dispatch.settlement.dto.SettlementQuery;
import tech.intematrix.dispatch.settlement.dto.SettlementVO;
import tech.intematrix.dispatch.settlement.entity.CommissionRule;
import tech.intematrix.dispatch.settlement.entity.Settlement;
import tech.intematrix.dispatch.settlement.entity.SettlementItem;
import tech.intematrix.dispatch.settlement.mapper.CommissionRuleMapper;
import tech.intematrix.dispatch.settlement.mapper.SettlementItemMapper;
import tech.intematrix.dispatch.settlement.mapper.SettlementMapper;
import tech.intematrix.dispatch.system.ConfigService;
import tech.intematrix.dispatch.tech.entity.Technician;
import tech.intematrix.dispatch.tech.mapper.TechnicianMapper;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDateTime;
import java.time.YearMonth;
import java.time.format.DateTimeFormatter;
import java.time.format.DateTimeParseException;
import java.util.ArrayList;
import java.util.Collection;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.stream.Collectors;

/**
 * 月度提成结算。
 * <p>
 * 三条硬约束：同月同师傅一张单（表唯一键）；CONFIRMED 后金额冻结，要改只能走调整并退回待确认；
 * 每一分钱都能回溯到「哪一单、哪条规则、基数多少、费率多少」。
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class SettlementService {

    private static final DateTimeFormatter MONTH_FMT = DateTimeFormatter.ofPattern("yyyy-MM");
    private static final String KEY_MIN_AMOUNT = "settlement.min_amount";

    private final SettlementMapper settlementMapper;
    private final SettlementItemMapper itemMapper;
    private final CommissionRuleMapper ruleMapper;
    private final WorkOrderMapper orderMapper;
    private final TechnicianMapper technicianMapper;
    private final CommissionRuleService ruleService;
    private final ConfigService configService;

    // ---------------------------------------------------------------- 试算

    /**
     * 试算不落库。后台先看一遍「点生成会发生什么」，确认后再生成。
     */
    public PreviewVO preview(String month) {
        YearMonth ym = parseMonth(month);
        Map<Long, List<WorkOrder>> grouped = ordersByTech(ym);
        List<CommissionRule> rules = ruleService.activeRules();
        Map<Long, Technician> techMap = techMap(grouped.keySet());
        Map<Long, Settlement> exists = existsOf(ym);
        BigDecimal minAmount = minAmount();

        PreviewVO vo = new PreviewVO();
        vo.setMonth(ym.format(MONTH_FMT));
        vo.setTechnicians(new ArrayList<>());
        vo.setSkipped(new ArrayList<>());

        BigDecimal totalCommission = BigDecimal.ZERO;
        BigDecimal totalAmount = BigDecimal.ZERO;
        int totalOrders = 0;

        for (Map.Entry<Long, List<WorkOrder>> e : grouped.entrySet()) {
            Calc calc = calc(e.getKey(), e.getValue(), rules, techMap);
            calc.vo.setSettleMonth(ym.format(MONTH_FMT));
            Settlement existing = exists.get(e.getKey());
            if (existing != null) {
                calc.vo.setExists(true);
                calc.vo.setExistsStatus(existing.getStatus());
            }
            if (calc.vo.getCommissionAmount().compareTo(minAmount) < 0) {
                Technician t = techMap.get(e.getKey());
                vo.getSkipped().add(new PreviewVO.Skipped(e.getKey(),
                        t == null ? null : t.getTechNo(),
                        t == null ? null : t.getName(),
                        calc.vo.getCommissionAmount(),
                        "合计 " + calc.vo.getCommissionAmount().toPlainString()
                                + " 元低于结算门槛 " + minAmount.toPlainString() + " 元"));
                continue;
            }
            vo.getTechnicians().add(calc.vo);
            totalCommission = totalCommission.add(calc.vo.getCommissionAmount());
            totalAmount = totalAmount.add(calc.vo.getTotalAmount());
            totalOrders += calc.vo.getOrderCount();
        }
        vo.setOrderCount(totalOrders);
        vo.setTotalAmount(scale(totalAmount));
        vo.setCommissionAmount(scale(totalCommission));
        return vo;
    }

    // ---------------------------------------------------------------- 生成

    @Transactional
    public GenerateResultVO generate(GenerateRequest req, LoginUser user) {
        YearMonth ym = parseMonth(req.getMonth());
        Map<Long, List<WorkOrder>> grouped = ordersByTech(ym);
        if (req.getTechnicianIds() != null && !req.getTechnicianIds().isEmpty()) {
            Set<Long> wanted = Set.copyOf(req.getTechnicianIds());
            grouped = grouped.entrySet().stream()
                    .filter(e -> wanted.contains(e.getKey()))
                    .collect(Collectors.toMap(Map.Entry::getKey, Map.Entry::getValue,
                            (a, b) -> a, LinkedHashMap::new));
        }

        List<CommissionRule> rules = ruleService.activeRules();
        Map<Long, Technician> techMap = techMap(grouped.keySet());
        Map<Long, Settlement> exists = existsOf(ym);
        BigDecimal minAmount = minAmount();

        GenerateResultVO result = new GenerateResultVO();
        result.setMonth(ym.format(MONTH_FMT));

        for (Map.Entry<Long, List<WorkOrder>> e : grouped.entrySet()) {
            Long techId = e.getKey();
            Technician tech = techMap.get(techId);
            Calc calc = calc(techId, e.getValue(), rules, techMap);
            calc.vo.setSettleMonth(ym.format(MONTH_FMT));

            Settlement existing = exists.get(techId);
            if (existing != null && Settlement.CONFIRMED.equals(existing.getStatus())) {
                result.getSkipped().add(skip(tech, calc, "该月结算单已确认，不可重算；如需改金额请走调整"));
                continue;
            }
            if (calc.vo.getCommissionAmount().compareTo(minAmount) < 0) {
                result.getSkipped().add(skip(tech, calc, "合计 " + calc.vo.getCommissionAmount().toPlainString()
                        + " 元低于结算门槛 " + minAmount.toPlainString() + " 元"));
                continue;
            }
            if (existing != null && pendingDisputes(existing.getId()) > 0) {
                result.getSkipped().add(skip(tech, calc, "存在待处理申诉，处理完再重算，避免把申诉记录冲掉"));
                continue;
            }

            Settlement settlement = existing == null ? new Settlement() : existing;
            settlement.setSettleMonth(ym.format(MONTH_FMT));
            settlement.setTechnicianId(techId);
            settlement.setOrderCount(calc.vo.getOrderCount());
            settlement.setTotalAmount(calc.vo.getTotalAmount());
            settlement.setCommissionAmount(calc.vo.getCommissionAmount());
            settlement.setDisputeCount(0);
            settlement.setStatus(Settlement.DRAFT);
            settlement.setGeneratedBy(user.getUserId());
            settlement.setGeneratedAt(LocalDateTime.now());
            settlement.setUpdatedAt(LocalDateTime.now());

            try {
                if (existing == null) {
                    settlement.setVersion(1);
                    settlementMapper.insert(settlement);
                } else {
                    // 重算：清掉旧明细再重建，version 由乐观锁插件自增
                    itemMapper.delete(new LambdaQueryWrapper<SettlementItem>()
                            .eq(SettlementItem::getSettlementId, settlement.getId()));
                    if (settlementMapper.updateById(settlement) == 0) {
                        throw new BizException(ErrorCode.OPERATION_DENIED, "结算单已被他人修改，请刷新后重试");
                    }
                }
            } catch (DuplicateKeyException dup) {
                // 两人同时点生成，唯一键兜底
                throw new BizException(ErrorCode.OPERATION_DENIED,
                        "该师傅本月结算单已被他人生成，请刷新后重试");
            }

            List<SettlementItem> items = calc.items.stream()
                    .map(i -> {
                        i.setSettlementId(settlement.getId());
                        i.setCreatedAt(LocalDateTime.now());
                        return i;
                    })
                    .toList();
            items.forEach(itemMapper::insert);

            SettlementVO vo = toVO(settlement, tech);
            result.getGenerated().add(vo);
            log.info("结算生成 month={} tech={} orders={} commission={}",
                    vo.getSettleMonth(), techId, vo.getOrderCount(), vo.getCommissionAmount());
        }
        return result;
    }

    private PreviewVO.Skipped skip(Technician tech, Calc calc, String reason) {
        return new PreviewVO.Skipped(calc.vo.getTechnicianId(),
                tech == null ? null : tech.getTechNo(),
                tech == null ? null : tech.getName(),
                calc.vo.getCommissionAmount(), reason);
    }

    // ---------------------------------------------------------------- 确认

    @Transactional
    public SettlementVO confirm(Long id, LoginUser user) {
        Settlement settlement = requireSettlement(id);
        if (Settlement.CONFIRMED.equals(settlement.getStatus())) {
            throw new BizException(ErrorCode.OPERATION_DENIED, "该结算单已确认");
        }
        long pending = pendingDisputes(id);
        if (pending > 0) {
            throw new BizException(ErrorCode.OPERATION_DENIED,
                    "还有 " + pending + " 条申诉待处理，处理完再确认");
        }
        settlement.setStatus(Settlement.CONFIRMED);
        settlement.setUpdatedAt(LocalDateTime.now());
        // 影响行数为 0 说明 version 已被别人改过（乐观锁）
        if (settlementMapper.updateById(settlement) == 0) {
            throw new BizException(ErrorCode.OPERATION_DENIED, "结算单已被他人处理，请刷新后重试");
        }
        log.info("结算确认 id={} tech={} by={}", id, settlement.getTechnicianId(), user.getUserId());
        return toVO(settlement, technicianMapper.selectById(settlement.getTechnicianId()));
    }

    // ---------------------------------------------------------------- 查询

    public PageResult<SettlementVO> page(SettlementQuery q) {
        LambdaQueryWrapper<Settlement> w = new LambdaQueryWrapper<>();
        if (q.getMonth() != null && !q.getMonth().isBlank()) {
            w.eq(Settlement::getSettleMonth, q.getMonth().trim());
        }
        if (q.getTechnicianId() != null) {
            w.eq(Settlement::getTechnicianId, q.getTechnicianId());
        }
        if (q.getStatus() != null && !q.getStatus().isBlank()) {
            w.eq(Settlement::getStatus, q.getStatus().trim());
        }
        w.orderByDesc(Settlement::getSettleMonth).orderByAsc(Settlement::getTechnicianId);

        Page<Settlement> page = settlementMapper.selectPage(new Page<>(q.getPageNo(), q.getPageSize()), w);
        Map<Long, Technician> map = techMap(page.getRecords().stream()
                .map(Settlement::getTechnicianId).filter(Objects::nonNull).toList());
        List<SettlementVO> vos = page.getRecords().stream()
                .map(s -> toVO(s, map.get(s.getTechnicianId())))
                .toList();
        return PageResult.of(vos, page.getTotal(), q.getPageNo(), q.getPageSize());
    }

    public SettlementDetailVO detail(Long id) {
        Settlement settlement = requireSettlement(id);
        SettlementDetailVO vo = new SettlementDetailVO();
        vo.setSettlement(toVO(settlement, technicianMapper.selectById(settlement.getTechnicianId())));
        vo.setItems(itemsOf(settlement));
        return vo;
    }

    /** 师傅端：只看自己的，按月份倒序 */
    public List<SettlementDetailVO> appList(Long techId, String month) {
        LambdaQueryWrapper<Settlement> w = new LambdaQueryWrapper<Settlement>()
                .eq(Settlement::getTechnicianId, techId);
        if (month != null && !month.isBlank()) {
            w.eq(Settlement::getSettleMonth, month.trim());
        }
        w.orderByDesc(Settlement::getSettleMonth);
        List<Settlement> list = settlementMapper.selectList(w);
        Technician tech = technicianMapper.selectById(techId);
        return list.stream().map(s -> {
            SettlementDetailVO vo = new SettlementDetailVO();
            vo.setSettlement(toVO(s, tech));
            vo.setItems(itemsOf(s));
            return vo;
        }).toList();
    }

    // ---------------------------------------------------------------- 调整与申诉

    @Transactional
    public SettlementItemVO adjust(Long itemId, AdjustRequest req, LoginUser user) {
        SettlementItem item = requireItem(itemId);
        Settlement settlement = requireSettlement(item.getSettlementId());

        BigDecimal target = scale(req.getAmount());
        if (target.compareTo(scale(item.getCommissionAmount())) == 0) {
            throw new BizException(ErrorCode.OPERATION_DENIED, "金额没有变化，无需调整");
        }

        // 已确认 = 金额已对外生效。此时改钱必须留痕，并把单子退回待确认，
        // 由财务看过新金额后重新确认，避免「已发放的金额被静默改写」。
        boolean reopening = Settlement.CONFIRMED.equals(settlement.getStatus());
        if (reopening) {
            settlement.setStatus(Settlement.DRAFT);
        }

        if (item.getOriginalAmount() == null) {
            // 首次调整记下原值，后面再调都以最初金额为基准展示
            item.setOriginalAmount(item.getCommissionAmount());
        }
        item.setAdjustedAmount(target);
        item.setCommissionAmount(target);
        item.setDisputeFlag(1);
        item.setDisputeStatus(SettlementItem.DISPUTE_ADJUSTED);
        if (item.getDisputeReason() == null) {
            item.setDisputeReason(req.getRemark());
        }
        item.setAdjustBy(user.getUserId());
        item.setAdjustAt(LocalDateTime.now());
        item.setAdjustRemark(req.getRemark());
        itemMapper.updateById(item);

        recalc(settlement);
        log.info("结算调整 item={} order={} {} -> {} by={} reason={} 已确认退回={}",
                itemId, item.getOrderNo(), item.getOriginalAmount(), item.getCommissionAmount(),
                user.getUserId(), req.getRemark(), reopening);
        SettlementItemVO vo = toItemVO(item, orderMapper.selectById(item.getOrderId()), ruleMap(List.of(item)));
        vo.setSettlementStatus(settlement.getStatus());
        return vo;
    }

    @Transactional
    public SettlementItemVO dispute(Long itemId, DisputeRequest req, Long techId) {
        SettlementItem item = requireItem(itemId);
        if (!Objects.equals(item.getTechnicianId(), techId)) {
            throw new BizException(ErrorCode.ORDER_NOT_BELONG_TO_TECH, "只能对自己的提成提出申诉");
        }
        Settlement settlement = requireSettlement(item.getSettlementId());
        // 已确认的单财务已经对过账，再收申诉只会让 dispute_count 与已确认金额打架，
        // 只能走人工客服，不进系统流程。
        if (Settlement.CONFIRMED.equals(settlement.getStatus())) {
            throw new BizException(ErrorCode.OPERATION_DENIED,
                    "该月结算单已确认，无法再在线申诉；确有异议请联系客服人工核对");
        }
        if (SettlementItem.DISPUTE_PENDING.equals(item.getDisputeStatus())) {
            throw new BizException(ErrorCode.OPERATION_DENIED, "该笔已提交申诉，请等待处理");
        }
        if (SettlementItem.DISPUTE_ADJUSTED.equals(item.getDisputeStatus())) {
            throw new BizException(ErrorCode.OPERATION_DENIED, "该笔已调整过，如仍有异议请联系客服");
        }
        item.setDisputeFlag(1);
        item.setDisputeStatus(SettlementItem.DISPUTE_PENDING);
        item.setDisputeReason(req.getReason().trim());
        itemMapper.updateById(item);

        recalc(settlement);
        SettlementItemVO vo = toItemVO(item, orderMapper.selectById(item.getOrderId()), ruleMap(List.of(item)));
        vo.setSettlementStatus(settlement.getStatus());
        return vo;
    }

    /** 申诉驳回：金额不动，但必须给理由，师傅端能看到「已驳回 + 原因」 */
    @Transactional
    public SettlementItemVO reject(Long itemId, RejectRequest req, LoginUser user) {
        SettlementItem item = requireItem(itemId);
        Settlement settlement = requireSettlement(item.getSettlementId());
        if (!SettlementItem.DISPUTE_PENDING.equals(item.getDisputeStatus())) {
            throw new BizException(ErrorCode.OPERATION_DENIED, "只有待处理的申诉可以驳回");
        }
        item.setDisputeStatus(SettlementItem.DISPUTE_REJECTED);
        item.setAdjustBy(user.getUserId());
        item.setAdjustAt(LocalDateTime.now());
        item.setAdjustRemark(req.getReason().trim());
        itemMapper.updateById(item);

        recalc(settlement);
        log.info("申诉驳回 item={} order={} tech={} by={} reason={}", itemId, item.getOrderNo(),
                item.getTechnicianId(), user.getUserId(), req.getReason());
        SettlementItemVO vo = toItemVO(item, orderMapper.selectById(item.getOrderId()), ruleMap(List.of(item)));
        vo.setSettlementStatus(settlement.getStatus());
        return vo;
    }

    /** 申诉列表：后台处理用，默认只看待处理 */
    public List<SettlementItemVO> disputes(String month, String status) {
        LambdaQueryWrapper<Settlement> sw = new LambdaQueryWrapper<>();
        if (month != null && !month.isBlank()) {
            sw.eq(Settlement::getSettleMonth, month.trim());
        }
        List<Settlement> settles = settlementMapper.selectList(sw);
        if (settles.isEmpty()) {
            return List.of();
        }
        Map<Long, Settlement> sMap = settles.stream()
                .collect(Collectors.toMap(Settlement::getId, s -> s, (a, b) -> a));

        LambdaQueryWrapper<SettlementItem> iw = new LambdaQueryWrapper<SettlementItem>()
                .in(SettlementItem::getSettlementId, sMap.keySet())
                .orderByDesc(SettlementItem::getAdjustAt)
                .orderByDesc(SettlementItem::getCreatedAt);
        String ds = (status == null || status.isBlank()) ? SettlementItem.DISPUTE_PENDING : status.trim();
        if (!"ALL".equalsIgnoreCase(ds)) {
            iw.eq(SettlementItem::getDisputeStatus, ds);
        }
        List<SettlementItem> items = itemMapper.selectList(iw);
        if (items.isEmpty()) {
            return List.of();
        }
        Map<Long, WorkOrder> orders = new HashMap<>();
        orderMapper.selectBatchIds(items.stream().map(SettlementItem::getOrderId).distinct().toList())
                .forEach(o -> orders.put(o.getId(), o));
        Map<Long, CommissionRule> rules = ruleMap(items);
        Map<Long, Technician> techs = techMap(items.stream().map(SettlementItem::getTechnicianId).toList());
        return items.stream().map(i -> {
            SettlementItemVO vo = toItemVO(i, orders.get(i.getOrderId()), rules);
            fillTech(vo, techs.get(i.getTechnicianId()));
            Settlement st = sMap.get(i.getSettlementId());
            if (st != null) {
                vo.setSettlementMonth(st.getSettleMonth());
                vo.setSettlementStatus(st.getStatus());
            }
            return vo;
        }).toList();
    }

    // ---------------------------------------------------------------- 导出

    public byte[] export(String month) {
        YearMonth ym = parseMonth(month);
        List<Settlement> list = settlementMapper.selectList(new LambdaQueryWrapper<Settlement>()
                .eq(Settlement::getSettleMonth, ym.format(MONTH_FMT))
                .orderByAsc(Settlement::getTechnicianId));
        if (list.isEmpty()) {
            throw new BizException(ErrorCode.NOT_FOUND, "该月还没有结算单，请先生成");
        }
        Map<Long, Technician> map = techMap(list.stream().map(Settlement::getTechnicianId).toList());
        List<SettlementItem> items = itemMapper.selectList(new LambdaQueryWrapper<SettlementItem>()
                .in(SettlementItem::getSettlementId, list.stream().map(Settlement::getId).toList())
                .orderByAsc(SettlementItem::getSettlementId)
                .orderByAsc(SettlementItem::getCreatedAt));
        Map<Long, WorkOrder> orders = new HashMap<>();
        if (!items.isEmpty()) {
            orderMapper.selectBatchIds(items.stream().map(SettlementItem::getOrderId).distinct().toList())
                    .forEach(o -> orders.put(o.getId(), o));
        }
        Map<Long, CommissionRule> rules = ruleMap(items);

        Map<Long, Long> itemTech = items.stream()
                .collect(Collectors.toMap(SettlementItem::getId, SettlementItem::getTechnicianId, (a, b) -> a));
        List<SettlementItemVO> itemVos = items.stream().map(i -> {
            SettlementItemVO vo = toItemVO(i, orders.get(i.getOrderId()), rules);
            fillTech(vo, map.get(itemTech.get(i.getId())));
            return vo;
        }).toList();
        return SettlementExcelWriter.write(ym.format(MONTH_FMT),
                list.stream().map(s -> toVO(s, map.get(s.getTechnicianId()))).toList(),
                itemVos);
    }

    // ---------------------------------------------------------------- 内部

    private record Calc(SettlementVO vo, List<SettlementItem> items) {
    }

    private Calc calc(Long techId, List<WorkOrder> orders, List<CommissionRule> rules,
                      Map<Long, Technician> techMap) {
        BigDecimal totalBase = BigDecimal.ZERO;
        BigDecimal totalCommission = BigDecimal.ZERO;
        List<SettlementItem> items = new ArrayList<>();

        for (WorkOrder order : orders) {
            CommissionRuleService.MatchResult m = ruleService.match(order, rules);
            totalBase = totalBase.add(m.baseAmount());
            totalCommission = totalCommission.add(m.commission());

            SettlementItem item = new SettlementItem();
            item.setOrderId(order.getId());
            item.setOrderNo(order.getOrderNo());
            item.setTechnicianId(techId);
            item.setRuleId(m.rule() == null ? null : m.rule().getId());
            item.setBaseAmount(m.baseAmount());
            item.setRate(m.rule() == null ? BigDecimal.ZERO : nvl(m.rule().getRate()));
            item.setCommissionAmount(m.commission());
            item.setDisputeFlag(0);
            item.setDisputeStatus(SettlementItem.DISPUTE_NONE);
            items.add(item);
        }

        SettlementVO vo = new SettlementVO();
        vo.setTechnicianId(techId);
        Technician tech = techMap.get(techId);
        if (tech != null) {
            vo.setTechNo(tech.getTechNo());
            vo.setTechnicianName(tech.getName());
        }
        vo.setOrderCount(orders.size());
        vo.setTotalAmount(scale(totalBase));
        vo.setCommissionAmount(scale(totalCommission));
        vo.setDisputeCount(0);
        vo.setStatus(Settlement.DRAFT);
        return new Calc(vo, items);
    }

    /** 当月已完工（含已回访）的单，按师傅分组 */
    private Map<Long, List<WorkOrder>> ordersByTech(YearMonth ym) {
        LocalDateTime start = ym.atDay(1).atStartOfDay();
        LocalDateTime end = ym.plusMonths(1).atDay(1).atStartOfDay();
        List<WorkOrder> orders = orderMapper.selectList(new LambdaQueryWrapper<WorkOrder>()
                .in(WorkOrder::getStatus, List.of(OrderStatus.COMPLETED.name(), OrderStatus.REVISITED.name()))
                .isNotNull(WorkOrder::getTechnicianId)
                .ge(WorkOrder::getFinishedAt, start)
                .lt(WorkOrder::getFinishedAt, end)
                .orderByAsc(WorkOrder::getFinishedAt));
        Map<Long, List<WorkOrder>> grouped = new LinkedHashMap<>();
        for (WorkOrder o : orders) {
            grouped.computeIfAbsent(o.getTechnicianId(), k -> new ArrayList<>()).add(o);
        }
        return grouped;
    }

    private Map<Long, Settlement> existsOf(YearMonth ym) {
        List<Settlement> list = settlementMapper.selectList(new LambdaQueryWrapper<Settlement>()
                .eq(Settlement::getSettleMonth, ym.format(MONTH_FMT)));
        return list.stream().collect(Collectors.toMap(Settlement::getTechnicianId, s -> s, (a, b) -> a));
    }

    private List<SettlementItemVO> itemsOf(Settlement settlement) {
        List<SettlementItem> items = itemMapper.selectList(new LambdaQueryWrapper<SettlementItem>()
                .eq(SettlementItem::getSettlementId, settlement.getId())
                .orderByAsc(SettlementItem::getCreatedAt));
        if (items.isEmpty()) {
            return List.of();
        }
        Map<Long, WorkOrder> orders = new HashMap<>();
        orderMapper.selectBatchIds(items.stream().map(SettlementItem::getOrderId).distinct().toList())
                .forEach(o -> orders.put(o.getId(), o));
        Map<Long, CommissionRule> rules = ruleMap(items);
        Technician tech = technicianMapper.selectById(settlement.getTechnicianId());
        return items.stream().map(i -> {
            SettlementItemVO vo = toItemVO(i, orders.get(i.getOrderId()), rules);
            fillTech(vo, tech);
            vo.setSettlementMonth(settlement.getSettleMonth());
            vo.setSettlementStatus(settlement.getStatus());
            return vo;
        }).toList();
    }

    /** 调整/申诉后重算单头汇总，明细金额始终是唯一事实来源 */
    private void recalc(Settlement settlement) {
        List<SettlementItem> items = itemMapper.selectList(new LambdaQueryWrapper<SettlementItem>()
                .eq(SettlementItem::getSettlementId, settlement.getId()));
        BigDecimal totalBase = BigDecimal.ZERO;
        BigDecimal totalCommission = BigDecimal.ZERO;
        int pending = 0;
        for (SettlementItem i : items) {
            totalBase = totalBase.add(nvl(i.getBaseAmount()));
            totalCommission = totalCommission.add(nvl(i.getCommissionAmount()));
            if (SettlementItem.DISPUTE_PENDING.equals(i.getDisputeStatus())) {
                pending++;
            }
        }
        settlement.setOrderCount(items.size());
        settlement.setTotalAmount(scale(totalBase));
        settlement.setCommissionAmount(scale(totalCommission));
        settlement.setDisputeCount(pending);
        settlement.setUpdatedAt(LocalDateTime.now());
        // 影响行数为 0 说明 version 被别人改过：明细已经动了，单头不能悄悄不更新
        if (settlementMapper.updateById(settlement) == 0) {
            throw new BizException(ErrorCode.OPERATION_DENIED, "结算单已被他人修改，请刷新后重试");
        }
    }

    private long pendingDisputes(Long settlementId) {
        return itemMapper.selectCount(new LambdaQueryWrapper<SettlementItem>()
                .eq(SettlementItem::getSettlementId, settlementId)
                .eq(SettlementItem::getDisputeStatus, SettlementItem.DISPUTE_PENDING));
    }

    private Settlement requireSettlement(Long id) {
        Settlement s = settlementMapper.selectById(id);
        if (s == null) {
            throw new BizException(ErrorCode.NOT_FOUND, "结算单不存在");
        }
        return s;
    }

    private SettlementItem requireItem(Long id) {
        SettlementItem item = itemMapper.selectById(id);
        if (item == null) {
            throw new BizException(ErrorCode.NOT_FOUND, "结算明细不存在");
        }
        return item;
    }

    private Map<Long, Technician> techMap(Collection<Long> ids) {
        List<Long> clean = ids.stream().filter(Objects::nonNull).distinct().toList();
        if (clean.isEmpty()) {
            return Map.of();
        }
        return technicianMapper.selectBatchIds(clean).stream()
                .collect(Collectors.toMap(Technician::getId, t -> t, (a, b) -> a));
    }

    private Map<Long, CommissionRule> ruleMap(List<SettlementItem> items) {
        List<Long> ids = items.stream().map(SettlementItem::getRuleId).filter(Objects::nonNull).distinct().toList();
        if (ids.isEmpty()) {
            return Map.of();
        }
        return ruleMapper.selectBatchIds(ids).stream()
                .collect(Collectors.toMap(CommissionRule::getId, r -> r, (a, b) -> a));
    }

    private SettlementVO toVO(Settlement s, Technician tech) {
        SettlementVO vo = new SettlementVO();
        vo.setId(s.getId());
        vo.setSettleMonth(s.getSettleMonth());
        vo.setTechnicianId(s.getTechnicianId());
        if (tech != null) {
            vo.setTechNo(tech.getTechNo());
            vo.setTechnicianName(tech.getName());
        }
        vo.setOrderCount(s.getOrderCount());
        vo.setTotalAmount(nvl(s.getTotalAmount()));
        vo.setCommissionAmount(nvl(s.getCommissionAmount()));
        vo.setDisputeCount(s.getDisputeCount() == null ? 0 : s.getDisputeCount());
        vo.setStatus(s.getStatus());
        vo.setGeneratedAt(s.getGeneratedAt());
        vo.setUpdatedAt(s.getUpdatedAt());
        vo.setExists(true);
        vo.setExistsStatus(s.getStatus());
        return vo;
    }

    private SettlementItemVO toItemVO(SettlementItem i, WorkOrder order, Map<Long, CommissionRule> rules) {
        SettlementItemVO vo = new SettlementItemVO();
        vo.setId(i.getId());
        vo.setSettlementId(i.getSettlementId());
        vo.setOrderId(i.getOrderId());
        vo.setOrderNo(i.getOrderNo());
        vo.setTechnicianId(i.getTechnicianId());
        if (order != null) {
            vo.setProjectType(CommissionRuleService.projectOf(order));
            vo.setFinishedAt(order.getFinishedAt());
        }
        vo.setRuleId(i.getRuleId());
        CommissionRule rule = i.getRuleId() == null ? null : rules.get(i.getRuleId());
        vo.setRuleName(rule == null ? null : rule.getRuleName());
        vo.setBaseAmount(nvl(i.getBaseAmount()));
        vo.setRate(nvl(i.getRate()));
        vo.setCommissionAmount(nvl(i.getCommissionAmount()));
        vo.setDisputeFlag(i.getDisputeFlag() == null ? 0 : i.getDisputeFlag());
        vo.setDisputeReason(i.getDisputeReason());
        vo.setDisputeStatus(i.getDisputeStatus());
        vo.setOriginalAmount(i.getOriginalAmount());
        vo.setAdjustedAmount(i.getAdjustedAmount());
        vo.setAdjustRemark(i.getAdjustRemark());
        vo.setAdjustAt(i.getAdjustAt());
        vo.setCreatedAt(i.getCreatedAt());
        return vo;
    }

    private void fillTech(SettlementItemVO vo, Technician tech) {
        if (tech != null) {
            vo.setTechNo(tech.getTechNo());
            vo.setTechnicianName(tech.getName());
        }
    }

    private BigDecimal minAmount() {
        return BigDecimal.valueOf(configService.getDouble(KEY_MIN_AMOUNT, 0)).setScale(2, RoundingMode.HALF_UP);
    }

    private static YearMonth parseMonth(String month) {
        if (month == null || month.isBlank()) {
            throw new BizException(ErrorCode.PARAM_INVALID, "请选择结算月份");
        }
        try {
            return YearMonth.parse(month.trim(), MONTH_FMT);
        } catch (DateTimeParseException e) {
            throw new BizException(ErrorCode.PARAM_INVALID, "月份格式应为 yyyy-MM");
        }
    }

    private static BigDecimal nvl(BigDecimal v) {
        return v == null ? BigDecimal.ZERO : v;
    }

    private static BigDecimal scale(BigDecimal v) {
        return nvl(v).setScale(2, RoundingMode.HALF_UP);
    }
}
