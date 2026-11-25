package tech.intematrix.dispatch.file;

import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;
import tech.intematrix.dispatch.common.ApiResponse;

import java.util.Map;

/**
 * 通用文件上传。照片、签名都走这里，业务表只存返回的 URL。
 */
@RestController
@RequestMapping("/api/files")
@RequiredArgsConstructor
public class FileController {

    private final FileStorageService storageService;

    @PostMapping("/upload")
    public ApiResponse<Map<String, Object>> upload(@RequestParam("file") MultipartFile file) {
        FileStorageService.StoredFile stored = storageService.store(file);
        return ApiResponse.ok(Map.of(
                "url", stored.url(),
                "size", stored.size(),
                "contentType", stored.contentType()
        ));
    }
}
