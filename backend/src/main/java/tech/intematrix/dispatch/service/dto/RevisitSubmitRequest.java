package tech.intematrix.dispatch.service.dto;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import lombok.Data;

@Data
public class RevisitSubmitRequest {
    @NotNull(message = "请给客户评分")
    @Min(value = 1, message = "评分最低为 1 星")
    @Max(value = 5, message = "评分最高为 5 星")
    private Integer score;

    @NotBlank(message = "请填写回访记录")
    @Size(max = 500, message = "回访记录不能超过 500 字")
    private String content;
}
