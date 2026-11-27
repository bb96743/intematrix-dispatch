package tech.intematrix.dispatch.system.dto;

import lombok.Data;

import java.time.LocalDateTime;

@Data
public class ConfigItemVO {

    private Long id;
    private String configKey;
    private String configValue;
    private String remark;
    private LocalDateTime updatedAt;
}
