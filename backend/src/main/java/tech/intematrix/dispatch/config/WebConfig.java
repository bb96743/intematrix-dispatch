package tech.intematrix.dispatch.config;

import lombok.RequiredArgsConstructor;
import org.springframework.context.annotation.Configuration;
import org.springframework.web.servlet.config.annotation.ResourceHandlerRegistry;
import org.springframework.web.servlet.config.annotation.WebMvcConfigurer;

import java.nio.file.Path;
import java.nio.file.Paths;

/**
 * 上传目录静态映射：/files/** -> dispatch.upload.dir
 */
@Configuration
@RequiredArgsConstructor
public class WebConfig implements WebMvcConfigurer {

    private final DispatchProperties props;

    @Override
    public void addResourceHandlers(ResourceHandlerRegistry registry) {
        Path dir = Paths.get(props.getUpload().getDir()).toAbsolutePath().normalize();
        registry.addResourceHandler(props.getUpload().getPublicPrefix() + "/**")
                .addResourceLocations("file:" + dir + "/");
    }
}
