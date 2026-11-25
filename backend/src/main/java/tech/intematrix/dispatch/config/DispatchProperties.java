package tech.intematrix.dispatch.config;

import lombok.Data;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.stereotype.Component;

/**
 * 业务配置：JWT、上传、打卡阈值
 */
@Data
@Component
@ConfigurationProperties(prefix = "dispatch")
public class DispatchProperties {

    private Jwt jwt = new Jwt();
    private Upload upload = new Upload();
    private Checkin checkin = new Checkin();

    @Data
    public static class Jwt {
        /** 生产环境必须用 JWT_SECRET 覆盖 */
        private String secret;
        private long adminExpireMinutes = 720;
        private long appExpireMinutes = 43200;
    }

    @Data
    public static class Upload {
        private String dir = "./data/uploads";
        private String publicPrefix = "/files";
    }

    @Data
    public static class Checkin {
        private double maxDeviationM = 500;
        private double maxAccuracyM = 100;
    }
}
