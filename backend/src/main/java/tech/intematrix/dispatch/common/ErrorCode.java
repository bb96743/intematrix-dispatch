package tech.intematrix.dispatch.common;

import lombok.Getter;

/**
 * 业务错误码。1xxx 通用，2xxx 认证权限，3xxx 工单状态机，4xxx 现场作业，5xxx 结算
 */
@Getter
public enum ErrorCode {

    PARAM_INVALID(1001, "参数不合法"),
    NOT_FOUND(1002, "数据不存在"),
    OPERATION_DENIED(1003, "操作不被允许"),
    SERVER_ERROR(1009, "服务器开小差了，请稍后再试"),

    UNAUTHORIZED(2001, "请先登录"),
    TOKEN_EXPIRED(2002, "登录已过期，请重新登录"),
    PASSWORD_ERROR(2003, "账号或密码错误"),
    ACCOUNT_DISABLED(2004, "账号已被停用"),
    NO_PERMISSION(2005, "没有该操作权限"),

    STATUS_TRANSITION_ILLEGAL(3001, "当前状态不允许该操作"),
    ORDER_ALREADY_ASSIGNED(3002, "该工单已指派给其他师傅"),
    ORDER_NOT_BELONG_TO_TECH(3003, "该工单不属于当前师傅"),
    COMPLETE_EVIDENCE_MISSING(3004, "请补齐安装前后照片、客户签名与收费登记后再完成工单"),

    CHECKIN_OUT_OF_RANGE(4001, "定位与工单地址偏差超出允许范围，已标记异常"),
    CHECKIN_DUPLICATE(4002, "短时间内重复打卡"),
    CHECKIN_NOT_PASSED(4003, "尚未完成有效打卡，无法开始服务"),
    PHOTO_WATERMARK_MISSING(4004, "照片缺少工单号与时间水印"),
    SIGNATURE_REQUIRED(4005, "请先由客户手写签名"),
    PART_STOCK_NOT_ENOUGH(4006, "配件库存不足"),

    SETTLEMENT_ALREADY_CONFIRMED(5001, "结算单已确认，不可重复生成");

    private final int code;
    private final String message;

    ErrorCode(int code, String message) {
        this.code = code;
        this.message = message;
    }
}
