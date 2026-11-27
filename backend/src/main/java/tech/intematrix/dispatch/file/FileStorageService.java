package tech.intematrix.dispatch.file;

import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.web.multipart.MultipartFile;
import tech.intematrix.dispatch.common.BizException;
import tech.intematrix.dispatch.common.ErrorCode;
import tech.intematrix.dispatch.config.DispatchProperties;

import java.io.IOException;
import java.io.InputStream;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.nio.file.StandardCopyOption;
import java.time.LocalDate;
import java.time.format.DateTimeFormatter;
import java.util.Locale;
import java.util.Set;
import java.util.UUID;

/**
 * 本地文件存储。
 * <p>
 * 只允许图片，文件名一律用 UUID 重写（不采信原始文件名，避免路径穿越与同名覆盖），
 * 按年/月/日分目录，避免单目录文件过多。
 * 生产环境可替换为 OSS/S3，只要保持 {@link #store} 的返回契约即可。
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class FileStorageService {

    private static final Set<String> ALLOWED_EXT = Set.of("jpg", "jpeg", "png", "webp");
    private static final Set<String> ALLOWED_CONTENT_TYPE =
            Set.of("image/jpeg", "image/jpg", "image/png", "image/webp");
    private static final long MAX_SIZE = 10L * 1024 * 1024;

    private final DispatchProperties props;

    public record StoredFile(String url, String relativePath, long size, String contentType) {
    }

    public StoredFile store(MultipartFile file) {
        if (file == null || file.isEmpty()) {
            throw new BizException(ErrorCode.PARAM_INVALID, "请选择要上传的文件");
        }
        if (file.getSize() > MAX_SIZE) {
            throw new BizException(ErrorCode.PARAM_INVALID, "文件超过 10MB，请压缩后再上传");
        }
        String contentType = file.getContentType() == null ? "" : file.getContentType().toLowerCase(Locale.ROOT);
        if (!ALLOWED_CONTENT_TYPE.contains(contentType)) {
            throw new BizException(ErrorCode.PARAM_INVALID, "只支持 JPG / PNG / WEBP 图片");
        }
        String ext = extensionOf(file.getOriginalFilename(), contentType);
        if (!ALLOWED_EXT.contains(ext)) {
            throw new BizException(ErrorCode.PARAM_INVALID, "图片格式不支持：" + ext);
        }

        String day = LocalDate.now().format(DateTimeFormatter.ofPattern("yyyy/MM/dd"));
        String filename = UUID.randomUUID().toString().replace("-", "") + "." + ext;
        Path baseDir = Paths.get(props.getUpload().getDir()).toAbsolutePath().normalize();
        Path targetDir = baseDir.resolve(day).normalize();
        if (!targetDir.startsWith(baseDir)) {
            // 理论不可达，防一手目录穿越
            throw new BizException(ErrorCode.OPERATION_DENIED, "非法的存储路径");
        }
        try {
            Files.createDirectories(targetDir);
            try (InputStream in = file.getInputStream()) {
                Files.copy(in, targetDir.resolve(filename), StandardCopyOption.REPLACE_EXISTING);
            }
        } catch (IOException e) {
            log.error("文件写入失败 dir={}", targetDir, e);
            throw new BizException(ErrorCode.SERVER_ERROR, "图片保存失败，请重试");
        }

        String relative = day + "/" + filename;
        String url = props.getUpload().getPublicPrefix() + "/" + relative;
        log.info("上传文件 {} size={} type={}", url, file.getSize(), contentType);
        return new StoredFile(url, relative, file.getSize(), contentType);
    }

    private String extensionOf(String originalName, String contentType) {
        if (originalName != null) {
            int dot = originalName.lastIndexOf('.');
            if (dot >= 0 && dot < originalName.length() - 1) {
                return originalName.substring(dot + 1).toLowerCase(Locale.ROOT);
            }
        }
        return switch (contentType) {
            case "image/png" -> "png";
            case "image/webp" -> "webp";
            default -> "jpg";
        };
    }
}
