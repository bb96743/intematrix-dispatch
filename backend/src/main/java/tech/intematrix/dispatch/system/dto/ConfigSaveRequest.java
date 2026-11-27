package tech.intematrix.dispatch.system.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import lombok.Data;

@Data
public class ConfigSaveRequest {

    @NotBlank(message = "配置项不能为空")
    private String configKey;

    @Size(max = 500, message = "配置值过长")
    private String configValue;
}
