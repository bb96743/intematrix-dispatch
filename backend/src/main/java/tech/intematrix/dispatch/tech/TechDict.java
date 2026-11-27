package tech.intematrix.dispatch.tech;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * 技能与结算方式字典。技能编码与派工推荐、提成规则里的 project_type 对应，不能随意改。
 */
public final class TechDict {

    public static final String SETTLE_MONTHLY = "MONTHLY";
    public static final String SETTLE_WEEKLY = "WEEKLY";
    public static final String SETTLE_PER_ORDER = "PER_ORDER";

    /** 技能编码 -> 名称，顺序即前端下拉顺序 */
    private static final Map<String, String> SKILLS = new LinkedHashMap<>();

    static {
        SKILLS.put("WATER_PURIFIER_INSTALL", "净水器安装");
        SKILLS.put("WATER_PURIFIER_REPAIR", "净水器维修");
        SKILLS.put("APPLIANCE_INSTALL", "家电安装");
        SKILLS.put("APPLIANCE_REPAIR", "家电维修");
    }

    private TechDict() {
    }

    public static Map<String, String> skills() {
        return SKILLS;
    }

    public static String skillName(String code) {
        return SKILLS.get(code);
    }

    public static boolean validSkill(String code) {
        return SKILLS.containsKey(code);
    }

    public static boolean validSettleMode(String mode) {
        return SETTLE_MONTHLY.equals(mode) || SETTLE_WEEKLY.equals(mode) || SETTLE_PER_ORDER.equals(mode);
    }

    public static List<String> settleModes() {
        return List.of(SETTLE_MONTHLY, SETTLE_WEEKLY, SETTLE_PER_ORDER);
    }
}
