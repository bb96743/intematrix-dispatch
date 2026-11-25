package tech.intematrix.dispatch.part;

import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import tech.intematrix.dispatch.common.ApiResponse;
import tech.intematrix.dispatch.part.dto.PartDocCreateRequest;
import tech.intematrix.dispatch.part.dto.PartDocVO;
import tech.intematrix.dispatch.part.dto.PartVO;
import tech.intematrix.dispatch.security.LoginUser;
import tech.intematrix.dispatch.security.SecurityUtils;

import java.util.List;

/**
 * 师傅端：可领配件、提交三单（领用 / 核销 / 退库）、我的单据。
 * 师傅 id 一律从登录态取，不接受前端传入，杜绝替别人建单。
 */
@RestController
@RequestMapping("/api/app")
@RequiredArgsConstructor
public class AppPartController {

    private final PartService partService;

    @GetMapping("/parts")
    public ApiResponse<List<PartVO>> parts(@RequestParam(required = false) String keyword) {
        return ApiResponse.ok(partService.availableParts(SecurityUtils.currentTechnicianId(), keyword));
    }

    @PostMapping("/part-docs")
    public ApiResponse<PartDocVO> create(@Valid @RequestBody PartDocCreateRequest req) {
        LoginUser user = SecurityUtils.current();
        req.setTechnicianId(SecurityUtils.currentTechnicianId());
        return ApiResponse.ok(partService.create(req, user.getUserId(), user.getRealName()));
    }

    @GetMapping("/part-docs/mine")
    public ApiResponse<List<PartDocVO>> mine(@RequestParam(defaultValue = "50") int limit) {
        return ApiResponse.ok(partService.myDocs(SecurityUtils.currentTechnicianId(), limit));
    }

    @GetMapping("/part-docs/{id}")
    public ApiResponse<PartDocVO> detail(@PathVariable Long id) {
        PartDocVO doc = partService.docDetail(id);
        if (!SecurityUtils.currentTechnicianId().equals(doc.getTechnicianId())) {
            throw new tech.intematrix.dispatch.common.BizException(
                    tech.intematrix.dispatch.common.ErrorCode.ORDER_NOT_BELONG_TO_TECH,
                    "只能查看自己的配件单据");
        }
        return ApiResponse.ok(doc);
    }
}
