package tech.intematrix.dispatch.order.dto;

import lombok.Data;
import tech.intematrix.dispatch.order.entity.OrderCharge;
import tech.intematrix.dispatch.order.entity.OrderPhoto;
import tech.intematrix.dispatch.order.entity.OrderSignature;

import java.util.ArrayList;
import java.util.List;

/**
 * 完工证据总览。师傅端用它渲染"还差什么"，后台用它做核验。
 */
@Data
public class EvidenceVO {

    private Long orderId;
    private String orderNo;

    private List<OrderPhoto> beforePhotos = new ArrayList<>();
    private List<OrderPhoto> afterPhotos = new ArrayList<>();
    private List<OrderPhoto> sitePhotos = new ArrayList<>();

    private OrderSignature signature;
    private OrderCharge charge;
    private CheckinVO checkin;

    /** 是否已满足完工条件 */
    private boolean completable;
    /** 缺失项说明，直接可展示给师傅 */
    private List<String> missing = new ArrayList<>();

    public int getPhotoCount() {
        return beforePhotos.size() + afterPhotos.size() + sitePhotos.size();
    }
}
