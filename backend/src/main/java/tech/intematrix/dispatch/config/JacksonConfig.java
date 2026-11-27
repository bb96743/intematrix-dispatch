package tech.intematrix.dispatch.config;

import com.fasterxml.jackson.databind.ser.std.ToStringSerializer;
import org.springframework.boot.autoconfigure.jackson.Jackson2ObjectMapperBuilderCustomizer;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/**
 * Jackson 全局序列化配置。
 * <p>
 * 雪花 ID 是 19 位，超出 JS Number 的安全整数范围（2^53-1），前端直接接收会静默丢精度，
 * 表现为"点详情查不到数据"或"审核了另一条"。统一把 Long 序列化成字符串，
 * 反序列化仍兼容数字与字符串两种入参。
 */
@Configuration
public class JacksonConfig {

    @Bean
    public Jackson2ObjectMapperBuilderCustomizer longToStringCustomizer() {
        return builder -> {
            builder.serializerByType(Long.class, ToStringSerializer.instance);
            builder.serializerByType(Long.TYPE, ToStringSerializer.instance);
        };
    }
}
