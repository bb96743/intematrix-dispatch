package tech.intematrix.dispatch.tech;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.baomidou.mybatisplus.core.conditions.update.LambdaUpdateWrapper;
import com.baomidou.mybatisplus.core.metadata.IPage;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tech.intematrix.dispatch.common.BizException;
import tech.intematrix.dispatch.common.ErrorCode;
import tech.intematrix.dispatch.common.PageResult;
import tech.intematrix.dispatch.system.entity.SysUser;
import tech.intematrix.dispatch.system.mapper.SysUserMapper;
import tech.intematrix.dispatch.tech.dto.CityOptionVO;
import tech.intematrix.dispatch.tech.dto.PasswordResetRequest;
import tech.intematrix.dispatch.tech.dto.SkillItemVO;
import tech.intematrix.dispatch.tech.dto.TechnicianOptionsVO;
import tech.intematrix.dispatch.tech.dto.TechnicianQuery;
import tech.intematrix.dispatch.tech.dto.TechnicianSaveRequest;
import tech.intematrix.dispatch.tech.dto.TechnicianVO;
import tech.intematrix.dispatch.tech.entity.Technician;
import tech.intematrix.dispatch.tech.entity.TechnicianSkill;
import tech.intematrix.dispatch.tech.mapper.TechnicianMapper;
import tech.intematrix.dispatch.tech.mapper.TechnicianSkillMapper;

import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.stream.Collectors;

/**
 * 师傅档案维护。新增师傅会同步创建师傅端登录账号（用户名 = 工号）。
 * 工号即登录名，创建后不允许修改；离职用「停用账号」，不删除档案（工单/结算仍引用）。
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class TechnicianAdminService {

    static final String DEFAULT_PASSWORD = "Tech@123";
    private static final int DEFAULT_SKILL_LEVEL = 3;

    private final TechnicianMapper techMapper;
    private final TechnicianSkillMapper skillMapper;
    private final SysUserMapper userMapper;
    private final PasswordEncoder passwordEncoder;

    public PageResult<TechnicianVO> page(TechnicianQuery q) {
        long pageNo = Math.max(1, q.getPageNo());
        long pageSize = q.getPageSize() <= 0 ? 10 : Math.min(q.getPageSize(), 100);
        q.setPageNo(pageNo);
        q.setPageSize(pageSize);

        IPage<TechnicianVO> page = techMapper.pageVO(new Page<>(pageNo, pageSize), q);
        fillSkills(page.getRecords());
        return PageResult.of(page.getRecords(), page.getTotal(), pageNo, pageSize);
    }

    public TechnicianVO detail(Long id) {
        Technician t = getOrThrow(id);
        TechnicianVO vo = toVO(t);
        fillSkills(List.of(vo));
        if (t.getUserId() != null) {
            SysUser user = userMapper.selectById(t.getUserId());
            vo.setAccountStatus(user == null ? null : user.getStatus());
        }
        return vo;
    }

    @Transactional
    public TechnicianVO create(TechnicianSaveRequest req) {
        String techNo = req.getTechNo() == null ? "" : req.getTechNo().trim();
        if (techNo.isEmpty()) {
            techNo = nextTechNo();
        }
        assertTechNoAvailable(techNo);

        String settleMode = normalizeSettleMode(req.getSettleMode());
        List<String> skillCodes = normalizeSkills(req.getSkillCodes());
        String rawPassword = req.getPassword() == null || req.getPassword().isBlank()
                ? DEFAULT_PASSWORD : req.getPassword();

        SysUser user = new SysUser();
        user.setUsername(techNo);
        user.setPassword(passwordEncoder.encode(rawPassword));
        user.setRealName(req.getName().trim());
        user.setPhone(req.getPhone().trim());
        user.setUserType("TECH");
        user.setStatus(1);
        user.setCreatedAt(LocalDateTime.now());
        try {
            userMapper.insert(user);
        } catch (DuplicateKeyException e) {
            throw new BizException(ErrorCode.OPERATION_DENIED, "工号 " + techNo + " 已被占用");
        }

        Technician t = new Technician();
        t.setUserId(user.getId());
        t.setTechNo(techNo);
        t.setName(req.getName().trim());
        t.setPhone(req.getPhone().trim());
        t.setCity(req.getCity().trim());
        t.setDistrict(req.getDistrict().trim());
        t.setOnDuty(req.getOnDuty() == null ? 1 : req.getOnDuty());
        t.setScore(new java.math.BigDecimal("5.00"));
        t.setCurrentOrders(0);
        t.setSettleMode(settleMode);
        try {
            techMapper.insert(t);
        } catch (DuplicateKeyException e) {
            throw new BizException(ErrorCode.OPERATION_DENIED, "工号 " + techNo + " 已存在");
        }

        replaceSkills(t.getId(), skillCodes);
        log.info("新增师傅 techNo={} name={} userId={}", techNo, t.getName(), user.getId());
        return detail(t.getId());
    }

    @Transactional
    public TechnicianVO update(Long id, TechnicianSaveRequest req) {
        Technician t = getOrThrow(id);
        if (req.getTechNo() != null && !req.getTechNo().isBlank()
                && !req.getTechNo().trim().equals(t.getTechNo())) {
            throw new BizException(ErrorCode.OPERATION_DENIED, "工号是登录名，创建后不可修改");
        }
        String settleMode = normalizeSettleMode(req.getSettleMode());
        List<String> skillCodes = normalizeSkills(req.getSkillCodes());

        // 只改表单字段，避开 current_orders / score 这类由业务链路维护的列
        techMapper.update(null, new LambdaUpdateWrapper<Technician>()
                .eq(Technician::getId, id)
                .set(Technician::getName, req.getName().trim())
                .set(Technician::getPhone, req.getPhone().trim())
                .set(Technician::getCity, req.getCity().trim())
                .set(Technician::getDistrict, req.getDistrict().trim())
                .set(Technician::getOnDuty, req.getOnDuty() == null ? t.getOnDuty() : req.getOnDuty())
                .set(Technician::getSettleMode, settleMode));

        if (t.getUserId() != null) {
            SysUser patch = new SysUser();
            patch.setId(t.getUserId());
            patch.setRealName(req.getName().trim());
            patch.setPhone(req.getPhone().trim());
            patch.setStatus(req.getAccountStatus() == null ? null : req.getAccountStatus());
            userMapper.updateById(patch);
        }

        replaceSkills(id, skillCodes);
        log.info("修改师傅 techNo={} 技能数={}", t.getTechNo(), skillCodes.size());
        return detail(id);
    }

    public TechnicianVO toggleDuty(Long id, Integer onDuty) {
        if (onDuty == null || (onDuty != 0 && onDuty != 1)) {
            throw new BizException(ErrorCode.PARAM_INVALID, "在岗状态只能是 0 或 1");
        }
        Technician t = getOrThrow(id);
        techMapper.update(null, new LambdaUpdateWrapper<Technician>()
                .eq(Technician::getId, id)
                .set(Technician::getOnDuty, onDuty));
        log.info("师傅 {} 在岗状态改为 {}", t.getTechNo(), onDuty);
        return detail(id);
    }

    /** 重置师傅端登录密码。已签发的 token 在过期前仍有效，需要立即失效只能停用账号。 */
    public void resetPassword(Long id, PasswordResetRequest req) {
        Technician t = getOrThrow(id);
        if (t.getUserId() == null) {
            throw new BizException(ErrorCode.OPERATION_DENIED, "该师傅未绑定登录账号");
        }
        SysUser user = userMapper.selectById(t.getUserId());
        if (user == null) {
            throw new BizException(ErrorCode.OPERATION_DENIED, "登录账号不存在，请检查数据");
        }
        if (!"TECH".equals(user.getUserType())) {
            throw new BizException(ErrorCode.OPERATION_DENIED, "该登录账号不是师傅账号");
        }
        String raw = req == null || req.getPassword() == null || req.getPassword().isBlank()
                ? DEFAULT_PASSWORD : req.getPassword();
        SysUser patch = new SysUser();
        patch.setId(user.getId());
        patch.setPassword(passwordEncoder.encode(raw));
        userMapper.updateById(patch);
        log.info("重置师傅 {} 密码", t.getTechNo());
    }

    public TechnicianOptionsVO options() {
        TechnicianOptionsVO vo = new TechnicianOptionsVO();
        vo.setSkills(TechDict.skills().entrySet().stream()
                .map(e -> new SkillItemVO(e.getKey(), e.getValue(), null))
                .toList());
        vo.setSettleModes(TechDict.settleModes());

        Map<String, List<String>> grouped = new LinkedHashMap<>();
        for (Map<String, Object> row : techMapper.listCityDistricts()) {
            String city = String.valueOf(row.get("city"));
            String district = String.valueOf(row.get("district"));
            grouped.computeIfAbsent(city, k -> new ArrayList<>()).add(district);
        }
        vo.setCities(grouped.entrySet().stream()
                .map(e -> new CityOptionVO(e.getKey(), e.getValue()))
                .toList());
        return vo;
    }

    // ------------------------------------------------------------ 内部

    private Technician getOrThrow(Long id) {
        Technician t = techMapper.selectById(id);
        if (t == null) {
            throw new BizException(ErrorCode.PARAM_INVALID, "师傅不存在");
        }
        return t;
    }

    private void assertTechNoAvailable(String techNo) {
        Long exists = techMapper.selectCount(new LambdaQueryWrapper<Technician>()
                .eq(Technician::getTechNo, techNo));
        if (exists != null && exists > 0) {
            throw new BizException(ErrorCode.OPERATION_DENIED, "工号 " + techNo + " 已存在");
        }
        if (userMapper.findByUsername(techNo) != null) {
            throw new BizException(ErrorCode.OPERATION_DENIED, "登录名 " + techNo + " 已被占用");
        }
    }

    /** 顺序取 T+序号，遇到占用就往后挪，最多试 100 次。 */
    private String nextTechNo() {
        int seq = techMapper.maxTechNoSeq();
        for (int i = 0; i < 100; i++) {
            String candidate = String.format("T%03d", seq + 1 + i);
            boolean used = userMapper.findByUsername(candidate) != null;
            if (!used) {
                return candidate;
            }
        }
        throw new BizException(ErrorCode.OPERATION_DENIED, "工号自动生成失败，请手动填写");
    }

    private String normalizeSettleMode(String mode) {
        if (mode == null || mode.isBlank()) {
            return TechDict.SETTLE_MONTHLY;
        }
        String value = mode.trim().toUpperCase();
        if (!TechDict.validSettleMode(value)) {
            throw new BizException(ErrorCode.PARAM_INVALID, "结算方式不合法");
        }
        return value;
    }

    /** 去重并校验技能编码；空列表表示不带技能（允许，派工时会降分）。 */
    private List<String> normalizeSkills(List<String> codes) {
        if (codes == null || codes.isEmpty()) {
            return List.of();
        }
        Set<String> unique = new LinkedHashSet<>();
        for (String code : codes) {
            if (code == null || code.isBlank()) {
                continue;
            }
            String value = code.trim().toUpperCase();
            if (!TechDict.validSkill(value)) {
                throw new BizException(ErrorCode.PARAM_INVALID, "未知技能：" + code);
            }
            unique.add(value);
        }
        return new ArrayList<>(unique);
    }

    /** 全量替换技能；已存在的技能保留原熟练度，新增的按默认 3 级。 */
    private void replaceSkills(Long techId, List<String> codes) {
        Map<String, Integer> existing = skillMapper.selectList(new LambdaQueryWrapper<TechnicianSkill>()
                        .eq(TechnicianSkill::getTechnicianId, techId))
                .stream()
                .collect(Collectors.toMap(TechnicianSkill::getSkillCode,
                        s -> s.getLevel() == null ? DEFAULT_SKILL_LEVEL : s.getLevel(), (a, b) -> a));
        skillMapper.delete(new LambdaQueryWrapper<TechnicianSkill>().eq(TechnicianSkill::getTechnicianId, techId));
        for (String code : codes) {
            TechnicianSkill skill = new TechnicianSkill();
            skill.setTechnicianId(techId);
            skill.setSkillCode(code);
            skill.setSkillName(TechDict.skillName(code));
            skill.setLevel(existing.getOrDefault(code, DEFAULT_SKILL_LEVEL));
            skillMapper.insert(skill);
        }
    }

    private void fillSkills(List<TechnicianVO> rows) {
        if (rows == null || rows.isEmpty()) {
            return;
        }
        List<Long> ids = rows.stream().map(TechnicianVO::getId).filter(java.util.Objects::nonNull).toList();
        if (ids.isEmpty()) {
            return;
        }
        Map<Long, List<TechnicianSkill>> grouped = skillMapper.listByTechIds(ids).stream()
                .collect(Collectors.groupingBy(TechnicianSkill::getTechnicianId));
        for (TechnicianVO row : rows) {
            List<SkillItemVO> skills = grouped.getOrDefault(row.getId(), List.of()).stream()
                    .sorted((a, b) -> a.getSkillCode().compareTo(b.getSkillCode()))
                    .map(s -> new SkillItemVO(s.getSkillCode(),
                            s.getSkillName() == null ? TechDict.skillName(s.getSkillCode()) : s.getSkillName(),
                            s.getLevel()))
                    .toList();
            row.setSkills(skills);
        }
    }

    private TechnicianVO toVO(Technician t) {
        TechnicianVO vo = new TechnicianVO();
        vo.setId(t.getId());
        vo.setUserId(t.getUserId());
        vo.setTechNo(t.getTechNo());
        vo.setName(t.getName());
        vo.setPhone(t.getPhone());
        vo.setCity(t.getCity());
        vo.setDistrict(t.getDistrict());
        vo.setOnDuty(t.getOnDuty());
        vo.setScore(t.getScore());
        vo.setCurrentOrders(t.getCurrentOrders());
        vo.setSettleMode(t.getSettleMode());
        vo.setLastReportAt(t.getLastReportAt());
        return vo;
    }
}
