package tech.intematrix.dispatch.part;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.baomidou.mybatisplus.core.conditions.update.LambdaUpdateWrapper;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tech.intematrix.dispatch.common.BizException;
import tech.intematrix.dispatch.common.ErrorCode;
import tech.intematrix.dispatch.common.PageResult;
import tech.intematrix.dispatch.order.OrderService;
import tech.intematrix.dispatch.order.entity.OrderCharge;
import tech.intematrix.dispatch.order.entity.WorkOrder;
import tech.intematrix.dispatch.order.mapper.OrderChargeMapper;
import tech.intematrix.dispatch.order.mapper.WorkOrderMapper;
import tech.intematrix.dispatch.part.dto.PartDocCreateRequest;
import tech.intematrix.dispatch.part.dto.PartDocItemRequest;
import tech.intematrix.dispatch.part.dto.PartDocQuery;
import tech.intematrix.dispatch.part.dto.PartDocVO;
import tech.intematrix.dispatch.part.dto.PartQuery;
import tech.intematrix.dispatch.part.dto.PartSaveRequest;
import tech.intematrix.dispatch.part.dto.PartStatsVO;
import tech.intematrix.dispatch.part.dto.PartVO;
import tech.intematrix.dispatch.part.dto.StockLogVO;
import tech.intematrix.dispatch.part.entity.Part;
import tech.intematrix.dispatch.part.entity.PartDocument;
import tech.intematrix.dispatch.part.entity.PartDocumentItem;
import tech.intematrix.dispatch.part.entity.PartStockLog;
import tech.intematrix.dispatch.part.mapper.PartDocumentItemMapper;
import tech.intematrix.dispatch.part.mapper.PartDocumentMapper;
import tech.intematrix.dispatch.part.mapper.PartMapper;
import tech.intematrix.dispatch.part.mapper.PartStockLogMapper;
import tech.intematrix.dispatch.system.entity.SysUser;
import tech.intematrix.dispatch.system.mapper.SysUserMapper;
import tech.intematrix.dispatch.tech.entity.Technician;
import tech.intematrix.dispatch.tech.mapper.TechnicianMapper;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.function.Function;
import java.util.stream.Collectors;

/**
 * 配件三单：领用（PICK）、核销（WRITE_OFF）、退库（RETURN）。
 *
 * <h3>库存与成本口径（三单闭环）</h3>
 * <pre>
 *   采购入库 ──▶ 仓库库存 ──领用(PICK 出库)──▶ 师傅手上 ──核销(WRITE_OFF 归集到工单)──▶ 材料费
 *                                   ▲                    │
 *                                   └────退库(RETURN 入库)┘
 * </pre>
 * <ul>
 *   <li>领用审批通过：仓库库存 −N，写 PICK 出库流水；</li>
 *   <li>核销审批通过：<b>不改总库存</b>（料已在师傅手上），只把金额归集到工单材料费，写一条 change_qty=0 的留痕流水；</li>
 *   <li>退库审批通过：仓库库存 +N，写 RETURN 入库流水；</li>
 *   <li>核销 / 退库数量都不得超过「已领未核销」，避免凭空消耗或凭空退回。</li>
 * </ul>
 * 出库用 {@code UPDATE ... WHERE stock >= qty} 原子扣减，20 个师傅同时领同一配件也不会超发。
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class PartService {

    private static final DateTimeFormatter DAY = DateTimeFormatter.ofPattern("yyyyMMdd");
    private static final List<String> DOC_TYPES = List.of("PICK", "WRITE_OFF", "RETURN");

    private final PartMapper partMapper;
    private final PartDocumentMapper docMapper;
    private final PartDocumentItemMapper itemMapper;
    private final PartStockLogMapper stockLogMapper;
    private final TechnicianMapper technicianMapper;
    private final WorkOrderMapper orderMapper;
    private final OrderChargeMapper chargeMapper;
    private final OrderService orderService;
    private final SysUserMapper userMapper;

    // ================================================================ 配件台账

    public PageResult<PartVO> pageParts(PartQuery q) {
        LambdaQueryWrapper<Part> w = new LambdaQueryWrapper<>();
        if (hasText(q.getKeyword())) {
            String kw = q.getKeyword().trim();
            w.and(x -> x.like(Part::getPartCode, kw).or().like(Part::getPartName, kw));
        }
        if (hasText(q.getCategory())) {
            w.eq(Part::getCategory, q.getCategory());
        }
        if (Boolean.TRUE.equals(q.getLowStock())) {
            w.apply("stock <= safety_stock");
        }
        w.orderByAsc(Part::getCategory, Part::getPartCode);

        Page<Part> page = partMapper.selectPage(new Page<>(q.getPageNo(), q.getPageSize()), w);
        List<PartVO> vos = page.getRecords().stream().map(this::toPartVO).toList();
        return PageResult.of(vos, page.getTotal(), q.getPageNo(), q.getPageSize());
    }

    /** 师傅端可领列表，附带「手上已领未核销」数量，方便师傅判断要不要再领 */
    public List<PartVO> availableParts(Long techId, String keyword) {
        LambdaQueryWrapper<Part> w = new LambdaQueryWrapper<>();
        if (hasText(keyword)) {
            String kw = keyword.trim();
            w.and(x -> x.like(Part::getPartCode, kw).or().like(Part::getPartName, kw));
        }
        w.orderByAsc(Part::getCategory, Part::getPartCode);
        return partMapper.selectList(w).stream().map(p -> {
            PartVO vo = toPartVO(p);
            vo.setOnHand(itemMapper.netPicked(techId, p.getId()));
            return vo;
        }).toList();
    }

    public List<String> categories() {
        return partMapper.selectList(new LambdaQueryWrapper<Part>().select(Part::getCategory)).stream()
                .map(Part::getCategory).filter(Objects::nonNull).distinct().sorted().toList();
    }

    @Transactional
    public PartVO savePart(PartSaveRequest req) {
        String code = req.getPartCode().trim();
        Part sameCode = partMapper.selectOne(new LambdaQueryWrapper<Part>().eq(Part::getPartCode, code).last("LIMIT 1"));
        if (sameCode != null && !sameCode.getId().equals(req.getId())) {
            throw new BizException(ErrorCode.PARAM_INVALID, "配件编码「" + code + "」已存在");
        }

        LocalDateTime now = LocalDateTime.now();
        if (req.getId() == null) {
            Part part = new Part();
            part.setPartCode(code);
            part.setPartName(req.getPartName().trim());
            part.setCategory(req.getCategory());
            part.setUnit(hasText(req.getUnit()) ? req.getUnit() : "个");
            part.setPrice(scale(req.getPrice()));
            part.setStock(req.getStock() == null ? 0 : req.getStock());
            part.setSafetyStock(req.getSafetyStock() == null ? 0 : req.getSafetyStock());
            part.setVersion(0);
            part.setCreatedAt(now);
            part.setUpdatedAt(now);
            partMapper.insert(part);

            if (part.getStock() > 0) {
                writeStockLog(part.getId(), "INIT", part.getStock(), 0, part.getStock(), null, null,
                        null, "期初导入");
            }
            return toPartVO(part);
        }

        Part exists = partMapper.selectById(req.getId());
        if (exists == null) {
            throw new BizException(ErrorCode.NOT_FOUND, "配件不存在");
        }
        Part patch = new Part();
        patch.setId(req.getId());
        patch.setPartCode(code);
        patch.setPartName(req.getPartName().trim());
        patch.setCategory(req.getCategory());
        patch.setUnit(hasText(req.getUnit()) ? req.getUnit() : exists.getUnit());
        patch.setPrice(scale(req.getPrice()));
        patch.setSafetyStock(req.getSafetyStock() == null ? exists.getSafetyStock() : req.getSafetyStock());
        patch.setUpdatedAt(now);
        // 库存只能由单据变动，编辑主数据时不允许直接改数
        partMapper.updateById(patch);
        return toPartVO(partMapper.selectById(req.getId()));
    }

    public List<StockLogVO> stockLogs(Long partId, int limit) {
        List<PartStockLog> logs = partId == null ? stockLogMapper.listAll(limit) : stockLogMapper.listByPart(partId, limit);
        if (logs.isEmpty()) {
            return List.of();
        }
        Map<Long, Part> partMap = partMapper.selectBatchIds(logs.stream()
                        .map(PartStockLog::getPartId).distinct().toList()).stream()
                .collect(Collectors.toMap(Part::getId, Function.identity()));
        Map<Long, String> docNoMap = docNoMap(logs.stream().map(PartStockLog::getBizId)
                .filter(Objects::nonNull).distinct().toList());
        Map<Long, String> orderNoMap = orderNoMap(logs.stream().map(PartStockLog::getOrderId)
                .filter(Objects::nonNull).distinct().toList());

        return logs.stream().map(l -> {
            StockLogVO vo = new StockLogVO();
            vo.setId(l.getId());
            vo.setPartId(l.getPartId());
            Part p = partMap.get(l.getPartId());
            if (p != null) {
                vo.setPartCode(p.getPartCode());
                vo.setPartName(p.getPartName());
                vo.setUnit(p.getUnit());
            }
            vo.setChangeType(l.getChangeType());
            vo.setChangeTypeLabel(StockLogVO.label(l.getChangeType()));
            vo.setChangeQty(l.getChangeQty());
            vo.setBeforeQty(l.getBeforeQty());
            vo.setAfterQty(l.getAfterQty());
            vo.setBizId(l.getBizId());
            vo.setDocNo(docNoMap.get(l.getBizId()));
            vo.setOrderId(l.getOrderId());
            vo.setOrderNo(orderNoMap.get(l.getOrderId()));
            vo.setRemark(l.getRemark());
            vo.setCreatedAt(l.getCreatedAt());
            return vo;
        }).toList();
    }

    // ================================================================ 三单

    public PageResult<PartDocVO> pageDocs(PartDocQuery q) {
        LambdaQueryWrapper<PartDocument> w = new LambdaQueryWrapper<>();
        if (hasText(q.getDocType())) {
            w.in(PartDocument::getDocType, Arrays.asList(q.getDocType().split(",")));
        }
        if (hasText(q.getStatus())) {
            w.in(PartDocument::getStatus, Arrays.asList(q.getStatus().split(",")));
        }
        if (q.getTechnicianId() != null) {
            w.eq(PartDocument::getTechnicianId, q.getTechnicianId());
        }
        if (q.getOrderId() != null) {
            w.eq(PartDocument::getOrderId, q.getOrderId());
        }
        if (hasText(q.getStartDate())) {
            w.ge(PartDocument::getCreatedAt, LocalDate.parse(q.getStartDate()).atStartOfDay());
        }
        if (hasText(q.getEndDate())) {
            w.lt(PartDocument::getCreatedAt, LocalDate.parse(q.getEndDate()).plusDays(1).atStartOfDay());
        }
        if (hasText(q.getKeyword())) {
            String kw = q.getKeyword().trim();
            List<Long> techIds = technicianMapper.selectList(new LambdaQueryWrapper<Technician>()
                            .like(Technician::getName, kw).or().like(Technician::getTechNo, kw))
                    .stream().map(Technician::getId).toList();
            List<Long> orderIds = orderMapper.selectList(new LambdaQueryWrapper<WorkOrder>()
                            .like(WorkOrder::getOrderNo, kw).or().like(WorkOrder::getCustomerName, kw))
                    .stream().map(WorkOrder::getId).toList();
            w.and(x -> {
                x.like(PartDocument::getDocNo, kw);
                if (!techIds.isEmpty()) {
                    x.or().in(PartDocument::getTechnicianId, techIds);
                }
                if (!orderIds.isEmpty()) {
                    x.or().in(PartDocument::getOrderId, orderIds);
                }
            });
        }
        w.orderByDesc(PartDocument::getCreatedAt);

        Page<PartDocument> page = docMapper.selectPage(new Page<>(q.getPageNo(), q.getPageSize()), w);
        List<PartDocVO> vos = toDocVOs(page.getRecords());
        return PageResult.of(vos, page.getTotal(), q.getPageNo(), q.getPageSize());
    }

    public PartDocVO docDetail(Long id) {
        PartDocument doc = docMapper.selectById(id);
        if (doc == null) {
            throw new BizException(ErrorCode.NOT_FOUND, "配件单据不存在");
        }
        return toDocVOs(List.of(doc)).get(0);
    }

    public List<PartDocVO> myDocs(Long techId, int limit) {
        List<PartDocument> docs = docMapper.selectList(new LambdaQueryWrapper<PartDocument>()
                .eq(PartDocument::getTechnicianId, techId)
                .orderByDesc(PartDocument::getCreatedAt)
                .last("LIMIT " + Math.max(1, Math.min(limit, 100))));
        return toDocVOs(docs);
    }

    @Transactional
    public PartDocVO create(PartDocCreateRequest req, Long operatorId, String operatorName) {
        String docType = req.getDocType().trim().toUpperCase();
        if (!DOC_TYPES.contains(docType)) {
            throw new BizException(ErrorCode.PARAM_INVALID, "单据类型只能为 PICK / WRITE_OFF / RETURN");
        }
        if (req.getTechnicianId() == null) {
            throw new BizException(ErrorCode.PARAM_INVALID, "请选择师傅");
        }
        Technician tech = technicianMapper.selectById(req.getTechnicianId());
        if (tech == null) {
            throw new BizException(ErrorCode.NOT_FOUND, "师傅不存在");
        }
        if (req.getItems() == null || req.getItems().isEmpty()) {
            throw new BizException(ErrorCode.PARAM_INVALID, "请至少添加一条配件明细");
        }

        // 同一配件多行合并，避免拆行绕过库存校验
        Map<Long, Integer> qtyMap = new LinkedHashMap<>();
        for (PartDocItemRequest it : req.getItems()) {
            qtyMap.merge(it.getPartId(), it.getQty(), Integer::sum);
        }
        Map<Long, Part> partMap = partMapper.selectBatchIds(qtyMap.keySet()).stream()
                .collect(Collectors.toMap(Part::getId, Function.identity()));
        for (Long partId : qtyMap.keySet()) {
            if (!partMap.containsKey(partId)) {
                throw new BizException(ErrorCode.NOT_FOUND, "配件不存在（id=" + partId + "）");
            }
        }

        // 核销必须挂在本人的工单上，避免把材料费记到别人单子
        WorkOrder order = null;
        if ("WRITE_OFF".equals(docType)) {
            if (req.getOrderId() == null) {
                throw new BizException(ErrorCode.PARAM_INVALID, "核销单必须关联工单");
            }
            order = orderMapper.selectById(req.getOrderId());
            if (order == null) {
                throw new BizException(ErrorCode.NOT_FOUND, "关联工单不存在");
            }
            if (!tech.getId().equals(order.getTechnicianId())) {
                throw new BizException(ErrorCode.ORDER_NOT_BELONG_TO_TECH,
                        "工单「" + order.getOrderNo() + "」不属于师傅「" + tech.getName() + "」");
            }
        } else if (req.getOrderId() != null) {
            // 领用 / 退库不挂工单：避免出现"某单领料"的伪归属，成本归集只认核销单
            order = null;
        }

        BigDecimal total = BigDecimal.ZERO;
        for (Map.Entry<Long, Integer> e : qtyMap.entrySet()) {
            Part p = partMap.get(e.getKey());
            int qty = e.getValue();
            if ("PICK".equals(docType)) {
                if (stockOf(p) < qty) {
                    throw new BizException(ErrorCode.PART_STOCK_NOT_ENOUGH,
                            "「" + p.getPartName() + "」库存仅 " + stockOf(p) + " " + p.getUnit() + "，不够领用 " + qty);
                }
            } else {
                // 核销 / 退库：不得超过已领未核销（含待审占用）
                int onHand = itemMapper.netPickedWithPending(tech.getId(), p.getId());
                if (onHand < qty) {
                    throw new BizException(ErrorCode.OPERATION_DENIED,
                            "师傅手上「" + p.getPartName() + "」仅 " + onHand + " " + p.getUnit()
                                    + "，无法" + ("WRITE_OFF".equals(docType) ? "核销" : "退回") + " " + qty + "，请先领用");
                }
            }
            total = total.add(scale(p.getPrice()).multiply(BigDecimal.valueOf(qty)));
        }

        PartDocument doc = new PartDocument();
        doc.setDocType(docType);
        doc.setTechnicianId(tech.getId());
        doc.setOrderId(order == null ? null : order.getId());
        doc.setTotalAmount(scale(total));
        doc.setStatus("PENDING");
        doc.setRemark(hasText(req.getRemark()) ? req.getRemark().trim() : null);
        doc.setCreatedAt(LocalDateTime.now());
        doc.setUpdatedAt(LocalDateTime.now());
        insertWithDocNo(doc);

        for (Map.Entry<Long, Integer> e : qtyMap.entrySet()) {
            Part p = partMap.get(e.getKey());
            PartDocumentItem item = new PartDocumentItem();
            item.setDocumentId(doc.getId());
            item.setPartId(p.getId());
            item.setPartName(p.getPartName());
            item.setQty(e.getValue());
            item.setPrice(scale(p.getPrice()));
            item.setAmount(scale(scale(p.getPrice()).multiply(BigDecimal.valueOf(e.getValue()))));
            item.setCreatedAt(LocalDateTime.now());
            itemMapper.insert(item);
        }

        log.info("配件单据创建 docNo={} type={} tech={} amount={} operator={}",
                doc.getDocNo(), docType, tech.getName(), doc.getTotalAmount(), operatorName);
        return docDetail(doc.getId());
    }

    /**
     * 审核：通过才落库存 / 成本，驳回不动账。
     * 驳回必须写原因，师傅端能看到，避免"单子被拒不知道为什么"。
     */
    @Transactional
    public PartDocVO audit(Long id, boolean pass, String remark, Long operatorId, String operatorName) {
        PartDocument doc = docMapper.selectById(id);
        if (doc == null) {
            throw new BizException(ErrorCode.NOT_FOUND, "配件单据不存在");
        }
        if (!"PENDING".equals(doc.getStatus())) {
            throw new BizException(ErrorCode.OPERATION_DENIED,
                    "该单据已" + PartDocVO.statusLabel(doc.getStatus()) + "，不能重复审核");
        }
        if (!pass && !hasText(remark)) {
            throw new BizException(ErrorCode.PARAM_INVALID, "驳回必须填写原因");
        }

        List<PartDocumentItem> items = itemMapper.listByDoc(id);

        if (pass) {
            switch (doc.getDocType()) {
                case "PICK" -> approvePick(doc, items, operatorId);
                case "RETURN" -> approveReturn(doc, items, operatorId);
                case "WRITE_OFF" -> approveWriteOff(doc, items, operatorId, operatorName);
                default -> throw new BizException(ErrorCode.PARAM_INVALID, "未知单据类型");
            }
        }

        docMapper.update(null, new LambdaUpdateWrapper<PartDocument>()
                .eq(PartDocument::getId, id)
                .set(PartDocument::getStatus, pass ? "APPROVED" : "REJECTED")
                .set(PartDocument::getAuditBy, operatorId)
                .set(PartDocument::getAuditAt, LocalDateTime.now())
                .set(PartDocument::getAuditRemark, hasText(remark) ? remark.trim() : null));

        log.info("配件单据审核 docNo={} pass={} operator={}", doc.getDocNo(), pass, operatorName);
        return docDetail(id);
    }

    public PartStatsVO stats() {
        PartStatsVO vo = new PartStatsVO();
        vo.setPickCount(countDoc("PICK", null));
        vo.setWriteOffCount(countDoc("WRITE_OFF", null));
        vo.setReturnCount(countDoc("RETURN", null));
        vo.setPendingCount(countDoc(null, "PENDING"));
        vo.setLowStockCount(partMapper.countLowStock());
        vo.setStockValue(partMapper.totalStockValue());

        LocalDateTime monthStart = LocalDate.now().withDayOfMonth(1).atStartOfDay();
        List<PartDocument> monthDocs = docMapper.selectList(new LambdaQueryWrapper<PartDocument>()
                .ge(PartDocument::getCreatedAt, monthStart)
                .eq(PartDocument::getStatus, "APPROVED"));
        vo.setMonthAmount(scale(monthDocs.stream()
                .map(d -> d.getTotalAmount() == null ? BigDecimal.ZERO : d.getTotalAmount())
                .reduce(BigDecimal.ZERO, BigDecimal::add)));
        return vo;
    }

    public List<Technician> technicians(String keyword) {
        LambdaQueryWrapper<Technician> w = new LambdaQueryWrapper<>();
        if (hasText(keyword)) {
            String kw = keyword.trim();
            w.and(x -> x.like(Technician::getName, kw).or().like(Technician::getTechNo, kw));
        }
        w.orderByAsc(Technician::getCity, Technician::getDistrict, Technician::getTechNo);
        return technicianMapper.selectList(w);
    }

    // ================================================================ 内部：审批落账

    private void approvePick(PartDocument doc, List<PartDocumentItem> items, Long operatorId) {
        for (PartDocumentItem item : items) {
            Part part = partMapper.selectById(item.getPartId());
            if (part == null) {
                throw new BizException(ErrorCode.NOT_FOUND, "配件「" + item.getPartName() + "」已删除，无法出库");
            }
            int before = stockOf(part);
            if (partMapper.deduct(part.getId(), item.getQty()) == 0) {
                Part latest = partMapper.selectById(part.getId());
                throw new BizException(ErrorCode.PART_STOCK_NOT_ENOUGH,
                        "「" + item.getPartName() + "」库存不足：现有 " + stockOf(latest)
                                + "，本单需要 " + item.getQty() + "，请调整数量或先采购入库");
            }
            writeStockLog(part.getId(), "PICK", -item.getQty(), before, before - item.getQty(),
                    doc.getId(), doc.getOrderId(), operatorId, "领用单 " + doc.getDocNo());
        }
    }

    private void approveReturn(PartDocument doc, List<PartDocumentItem> items, Long operatorId) {
        for (PartDocumentItem item : items) {
            Part part = partMapper.selectById(item.getPartId());
            if (part == null) {
                throw new BizException(ErrorCode.NOT_FOUND, "配件「" + item.getPartName() + "」已删除，无法退库");
            }
            assertOnHand(doc.getTechnicianId(), item, "退回");
            int before = stockOf(part);
            partMapper.addStock(part.getId(), item.getQty());
            writeStockLog(part.getId(), "RETURN", item.getQty(), before, before + item.getQty(),
                    doc.getId(), doc.getOrderId(), operatorId, "退库单 " + doc.getDocNo());
        }
    }

    private void approveWriteOff(PartDocument doc, List<PartDocumentItem> items, Long operatorId, String operatorName) {
        for (PartDocumentItem item : items) {
            assertOnHand(doc.getTechnicianId(), item, "核销");
            Part part = partMapper.selectById(item.getPartId());
            int stock = part == null ? 0 : stockOf(part);
            // 核销不改变仓库库存（料已在师傅手上），写一条 0 变动流水保证台账可追溯
            writeStockLog(item.getPartId(), "WRITE_OFF", 0, stock, stock,
                    doc.getId(), doc.getOrderId(), operatorId, "核销单 " + doc.getDocNo());
        }
        accumulateMaterialFee(doc, operatorId, operatorName);
    }

    /** 核销金额归集到工单材料费；已收款的工单不再改金额，避免与收款单打架 */
    private void accumulateMaterialFee(PartDocument doc, Long operatorId, String operatorName) {
        if (doc.getOrderId() == null) {
            return;
        }
        WorkOrder order = orderMapper.selectById(doc.getOrderId());
        if (order == null) {
            return;
        }
        OrderCharge charge = chargeMapper.findByOrder(order.getId());
        if (charge != null && "PAID".equals(charge.getPayStatus())) {
            log.info("工单 {} 已收款，核销 {} 不再回写材料费", order.getOrderNo(), doc.getDocNo());
            return;
        }
        BigDecimal door = order.getDoorFee() == null ? BigDecimal.ZERO : order.getDoorFee();
        BigDecimal material = (order.getMaterialFee() == null ? BigDecimal.ZERO : order.getMaterialFee())
                .add(doc.getTotalAmount() == null ? BigDecimal.ZERO : doc.getTotalAmount());
        orderMapper.update(null, new LambdaUpdateWrapper<WorkOrder>()
                .eq(WorkOrder::getId, order.getId())
                .set(WorkOrder::getMaterialFee, scale(material))
                .set(WorkOrder::getTotalFee, scale(door.add(material))));

        orderService.logEvent(order, operatorId, operatorName, "ADMIN",
                String.format("核销配件 %s：材料费 +%.2f 元，工单材料费合计 %.2f 元",
                        doc.getDocNo(), doc.getTotalAmount(), material));
    }

    private void assertOnHand(Long techId, PartDocumentItem item, String action) {
        int onHand = itemMapper.netPicked(techId, item.getPartId());
        if (onHand < item.getQty()) {
            throw new BizException(ErrorCode.OPERATION_DENIED,
                    "师傅手上「" + item.getPartName() + "」仅 " + onHand + "，无法" + action + " " + item.getQty()
                            + "，请核对该师傅的领用记录");
        }
    }

    // ================================================================ 内部：工具

    private void insertWithDocNo(PartDocument doc) {
        String prefix = switch (doc.getDocType()) {
            case "PICK" -> "LY";
            case "WRITE_OFF" -> "HX";
            default -> "TK";
        };
        String day = LocalDate.now().format(DAY);
        for (int attempt = 1; attempt <= 3; attempt++) {
            int seq = docMapper.maxSeq(prefix, day) + 1;
            doc.setDocNo(prefix + "-" + day + "-" + String.format("%03d", seq));
            try {
                docMapper.insert(doc);
                return;
            } catch (DuplicateKeyException e) {
                log.warn("单据号冲突 {}，第 {} 次重试", doc.getDocNo(), attempt);
            }
        }
        throw new BizException(ErrorCode.SERVER_ERROR, "单据号生成失败，请重试");
    }

    private void writeStockLog(Long partId, String type, int changeQty, int before, int after,
                               Long bizId, Long orderId, Long operatorId, String remark) {
        PartStockLog log = new PartStockLog();
        log.setPartId(partId);
        log.setChangeType(type);
        log.setChangeQty(changeQty);
        log.setBeforeQty(before);
        log.setAfterQty(after);
        log.setBizId(bizId);
        log.setOrderId(orderId);
        log.setOperatorId(operatorId);
        log.setRemark(remark);
        log.setCreatedAt(LocalDateTime.now());
        stockLogMapper.insert(log);
    }

    private List<PartDocVO> toDocVOs(List<PartDocument> docs) {
        if (docs.isEmpty()) {
            return List.of();
        }
        Map<Long, List<PartDocumentItem>> itemMap = itemMapper.listByDocIds(
                        docs.stream().map(PartDocument::getId).toList()).stream()
                .collect(Collectors.groupingBy(PartDocumentItem::getDocumentId));
        Map<Long, Technician> techMap = techMap(docs.stream().map(PartDocument::getTechnicianId)
                .filter(Objects::nonNull).distinct().toList());
        Map<Long, WorkOrder> orderMap = orderMap(docs.stream().map(PartDocument::getOrderId)
                .filter(Objects::nonNull).distinct().toList());
        Map<Long, Part> partMap = partMap(itemMap.values().stream().flatMap(List::stream)
                .map(PartDocumentItem::getPartId).distinct().toList());
        Map<Long, String> auditorNames = auditorNames(docs.stream().map(PartDocument::getAuditBy)
                .filter(Objects::nonNull).distinct().toList());

        List<PartDocVO> vos = new ArrayList<>();
        for (PartDocument doc : docs) {
            PartDocVO vo = new PartDocVO();
            vo.setId(doc.getId());
            vo.setDocNo(doc.getDocNo());
            vo.setDocType(doc.getDocType());
            vo.setDocTypeLabel(PartDocVO.typeLabel(doc.getDocType()));
            vo.setTechnicianId(doc.getTechnicianId());
            Technician tech = techMap.get(doc.getTechnicianId());
            if (tech != null) {
                vo.setTechnicianName(tech.getName());
                vo.setTechNo(tech.getTechNo());
            }
            vo.setOrderId(doc.getOrderId());
            WorkOrder order = doc.getOrderId() == null ? null : orderMap.get(doc.getOrderId());
            if (order != null) {
                vo.setOrderNo(order.getOrderNo());
                vo.setCustomerName(order.getCustomerName());
            }
            vo.setTotalAmount(doc.getTotalAmount());
            vo.setStatus(doc.getStatus());
            vo.setStatusLabel(PartDocVO.statusLabel(doc.getStatus()));
            vo.setRemark(doc.getRemark());
            vo.setAuditAt(doc.getAuditAt());
            vo.setAuditRemark(doc.getAuditRemark());
            if (doc.getAuditBy() != null) {
                vo.setAuditByName(auditorNames.get(doc.getAuditBy()));
            }
            vo.setCreatedAt(doc.getCreatedAt());

            for (PartDocumentItem item : itemMap.getOrDefault(doc.getId(), List.of())) {
                PartDocVO.Item iv = new PartDocVO.Item();
                iv.setPartId(item.getPartId());
                iv.setPartName(item.getPartName());
                iv.setQty(item.getQty());
                iv.setPrice(item.getPrice());
                iv.setAmount(item.getAmount());
                Part p = partMap.get(item.getPartId());
                if (p != null) {
                    iv.setPartCode(p.getPartCode());
                    iv.setUnit(p.getUnit());
                    iv.setStock(p.getStock());
                }
                vo.getItems().add(iv);
            }
            vos.add(vo);
        }
        return vos;
    }

    private Map<Long, String> auditorNames(List<Long> userIds) {
        if (userIds.isEmpty()) {
            return Map.of();
        }
        return userMapper.selectBatchIds(userIds).stream()
                .collect(Collectors.toMap(SysUser::getId, u -> u.getRealName() == null ? "" : u.getRealName()));
    }

    private PartVO toPartVO(Part p) {
        PartVO vo = new PartVO();
        vo.setId(p.getId());
        vo.setPartCode(p.getPartCode());
        vo.setPartName(p.getPartName());
        vo.setCategory(p.getCategory());
        vo.setUnit(p.getUnit());
        vo.setPrice(p.getPrice());
        vo.setStock(p.getStock());
        vo.setSafetyStock(p.getSafetyStock());
        vo.setLowStock(stockOf(p) <= (p.getSafetyStock() == null ? 0 : p.getSafetyStock()));
        vo.setStockValue(scale(scale(p.getPrice()).multiply(BigDecimal.valueOf(stockOf(p)))));
        return vo;
    }

    private long countDoc(String docType, String status) {
        LambdaQueryWrapper<PartDocument> w = new LambdaQueryWrapper<>();
        if (hasText(docType)) {
            w.eq(PartDocument::getDocType, docType);
        }
        if (hasText(status)) {
            w.eq(PartDocument::getStatus, status);
        }
        return docMapper.selectCount(w);
    }

    private Map<Long, Technician> techMap(List<Long> ids) {
        if (ids.isEmpty()) {
            return Map.of();
        }
        return technicianMapper.selectBatchIds(ids).stream()
                .collect(Collectors.toMap(Technician::getId, Function.identity()));
    }

    private Map<Long, WorkOrder> orderMap(List<Long> ids) {
        if (ids.isEmpty()) {
            return Map.of();
        }
        return orderMapper.selectBatchIds(ids).stream()
                .collect(Collectors.toMap(WorkOrder::getId, Function.identity()));
    }

    private Map<Long, Part> partMap(List<Long> ids) {
        if (ids.isEmpty()) {
            return Map.of();
        }
        return partMapper.selectBatchIds(ids).stream()
                .collect(Collectors.toMap(Part::getId, Function.identity()));
    }

    private Map<Long, String> docNoMap(List<Long> ids) {
        if (ids.isEmpty()) {
            return Map.of();
        }
        return docMapper.selectBatchIds(ids).stream()
                .collect(Collectors.toMap(PartDocument::getId, PartDocument::getDocNo));
    }

    private Map<Long, String> orderNoMap(List<Long> ids) {
        if (ids.isEmpty()) {
            return Map.of();
        }
        return orderMapper.selectBatchIds(ids).stream()
                .collect(Collectors.toMap(WorkOrder::getId, WorkOrder::getOrderNo));
    }

    private static int stockOf(Part p) {
        return p == null || p.getStock() == null ? 0 : p.getStock();
    }

    private static BigDecimal scale(BigDecimal v) {
        return (v == null ? BigDecimal.ZERO : v).setScale(2, RoundingMode.HALF_UP);
    }

    private static boolean hasText(String s) {
        return s != null && !s.isBlank();
    }
}
