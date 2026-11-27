package tech.intematrix.dispatch.settlement;

import org.apache.poi.ss.usermodel.BorderStyle;
import org.apache.poi.ss.usermodel.CellStyle;
import org.apache.poi.ss.usermodel.FillPatternType;
import org.apache.poi.ss.usermodel.Font;
import org.apache.poi.ss.usermodel.HorizontalAlignment;
import org.apache.poi.ss.usermodel.IndexedColors;
import org.apache.poi.ss.usermodel.Row;
import org.apache.poi.ss.usermodel.Sheet;
import org.apache.poi.xssf.usermodel.XSSFWorkbook;
import tech.intematrix.dispatch.common.BizException;
import tech.intematrix.dispatch.common.ErrorCode;
import tech.intematrix.dispatch.settlement.dto.SettlementItemVO;
import tech.intematrix.dispatch.settlement.dto.SettlementVO;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.math.BigDecimal;
import java.time.format.DateTimeFormatter;
import java.util.List;

/**
 * 结算单导出。两个 sheet：汇总给财务，明细给对账。
 * 金额写成数值 + 数字格式，留给人自己再算一遍的余地。
 */
final class SettlementExcelWriter {

    private static final DateTimeFormatter DT = DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm");

    private SettlementExcelWriter() {
    }

    static byte[] write(String month, List<SettlementVO> settlements, List<SettlementItemVO> items) {
        try (XSSFWorkbook wb = new XSSFWorkbook();
             ByteArrayOutputStream out = new ByteArrayOutputStream()) {

            CellStyle head = headStyle(wb);
            CellStyle money = moneyStyle(wb);
            CellStyle percent = percentStyle(wb);

            Sheet s1 = wb.createSheet("结算汇总");
            String[] h1 = {"月份", "工号", "姓名", "工单数", "工单总额", "应发提成", "待处理申诉", "状态", "生成时间"};
            header(s1, h1, head);
            int r = 1;
            for (SettlementVO v : settlements) {
                Row row = s1.createRow(r++);
                cell(row, 0, v.getSettleMonth());
                cell(row, 1, v.getTechNo());
                cell(row, 2, v.getTechnicianName());
                cell(row, 3, v.getOrderCount() == null ? 0 : v.getOrderCount());
                cell(row, 4, v.getTotalAmount(), money);
                cell(row, 5, v.getCommissionAmount(), money);
                cell(row, 6, v.getDisputeCount() == null ? 0 : v.getDisputeCount());
                cell(row, 7, statusText(v.getStatus()));
                cell(row, 8, v.getGeneratedAt() == null ? "" : DT.format(v.getGeneratedAt()));
            }
            widths(s1, new int[]{10, 10, 12, 9, 13, 13, 12, 10, 18});
            s1.createFreezePane(0, 1);

            Sheet s2 = wb.createSheet("结算明细");
            String[] h2 = {"月份", "工号", "姓名", "工单号", "项目", "完工时间", "命中规则",
                    "计费基数", "费率", "提成金额", "申诉状态", "调整前", "调整后", "调整原因"};
            header(s2, h2, head);
            r = 1;
            for (SettlementItemVO i : items) {
                Row row = s2.createRow(r++);
                cell(row, 0, month);
                cell(row, 1, i.getTechNo());
                cell(row, 2, i.getTechnicianName());
                cell(row, 3, i.getOrderNo());
                cell(row, 4, i.getProjectType());
                cell(row, 5, i.getFinishedAt() == null ? "" : DT.format(i.getFinishedAt()));
                cell(row, 6, i.getRuleName());
                cell(row, 7, i.getBaseAmount(), money);
                cell(row, 8, i.getRate(), percent);
                cell(row, 9, i.getCommissionAmount(), money);
                cell(row, 10, disputeText(i.getDisputeStatus()));
                cell(row, 11, i.getOriginalAmount(), money);
                cell(row, 12, i.getAdjustedAmount(), money);
                cell(row, 13, i.getAdjustRemark());
            }
            widths(s2, new int[]{10, 10, 12, 20, 16, 18, 22, 13, 9, 13, 12, 12, 12, 30});
            s2.createFreezePane(0, 1);

            wb.write(out);
            return out.toByteArray();
        } catch (IOException e) {
            throw new BizException(ErrorCode.SERVER_ERROR, "导出失败，请重试");
        }
    }

    private static void header(Sheet sheet, String[] titles, CellStyle style) {
        Row row = sheet.createRow(0);
        for (int i = 0; i < titles.length; i++) {
            cell(row, i, titles[i]);
            row.getCell(i).setCellStyle(style);
        }
    }

    private static void cell(Row row, int col, Object value) {
        if (value == null) {
            row.createCell(col).setBlank();
        } else if (value instanceof Integer n) {
            row.createCell(col).setCellValue(n.doubleValue());
        } else if (value instanceof BigDecimal d) {
            row.createCell(col).setCellValue(d.doubleValue());
        } else {
            row.createCell(col).setCellValue(String.valueOf(value));
        }
    }

    private static void cell(Row row, int col, BigDecimal value, CellStyle style) {
        cell(row, col, value == null ? BigDecimal.ZERO : value);
        row.getCell(col).setCellStyle(style);
    }

    private static void widths(Sheet sheet, int[] widths) {
        for (int i = 0; i < widths.length; i++) {
            sheet.setColumnWidth(i, widths[i] * 256);
        }
    }

    private static CellStyle headStyle(XSSFWorkbook wb) {
        CellStyle style = wb.createCellStyle();
        Font font = wb.createFont();
        font.setBold(true);
        style.setFont(font);
        style.setFillForegroundColor(IndexedColors.GREY_25_PERCENT.getIndex());
        style.setFillPattern(FillPatternType.SOLID_FOREGROUND);
        style.setAlignment(HorizontalAlignment.CENTER);
        style.setBorderBottom(BorderStyle.THIN);
        return style;
    }

    private static CellStyle moneyStyle(XSSFWorkbook wb) {
        CellStyle style = wb.createCellStyle();
        style.setDataFormat(wb.createDataFormat().getFormat("#,##0.00"));
        return style;
    }

    private static CellStyle percentStyle(XSSFWorkbook wb) {
        CellStyle style = wb.createCellStyle();
        style.setDataFormat(wb.createDataFormat().getFormat("0.00%"));
        return style;
    }

    private static String statusText(String status) {
        if (status == null) {
            return "";
        }
        return switch (status) {
            case "DRAFT" -> "草稿";
            case "CONFIRMED" -> "已确认";
            default -> status;
        };
    }

    private static String disputeText(String status) {
        if (status == null) {
            return "无";
        }
        return switch (status) {
            case "NONE" -> "无";
            case "PENDING" -> "待处理";
            case "ADJUSTED" -> "已调整";
            case "REJECTED" -> "已驳回";
            default -> status;
        };
    }
}
