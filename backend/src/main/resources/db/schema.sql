-- ============================================================
-- 上门维修派工系统 建表脚本
-- MySQL 8.0 / InnoDB / utf8mb4
-- 主键统一 bigint（应用层雪花 ID），时间统一 datetime
-- ============================================================

CREATE DATABASE IF NOT EXISTS `imer_dispatch`
  DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE `imer_dispatch`;

SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 0;

-- ------------------------------------------------------------
-- 1. 用户（后台账号 + 师傅登录账号）
-- ------------------------------------------------------------
DROP TABLE IF EXISTS `sys_user`;
CREATE TABLE `sys_user` (
  `id`            bigint       NOT NULL COMMENT '主键',
  `username`      varchar(64)  NOT NULL COMMENT '登录名',
  `password`      varchar(100) NOT NULL COMMENT 'BCrypt 密码',
  `real_name`     varchar(64)  NOT NULL COMMENT '姓名',
  `phone`         varchar(20)           DEFAULT NULL COMMENT '手机号',
  `user_type`     varchar(16)  NOT NULL DEFAULT 'ADMIN' COMMENT 'ADMIN 后台 / TECH 师傅',
  `status`        tinyint      NOT NULL DEFAULT 1 COMMENT '1 启用 0 停用',
  `last_login_at` datetime              DEFAULT NULL COMMENT '最后登录时间',
  `created_at`    datetime     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at`    datetime     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  `deleted`       tinyint      NOT NULL DEFAULT 0,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_username` (`username`),
  KEY `idx_user_type` (`user_type`, `status`)
) ENGINE = InnoDB COMMENT ='用户';

-- ------------------------------------------------------------
-- 2. 角色
-- ------------------------------------------------------------
DROP TABLE IF EXISTS `sys_role`;
CREATE TABLE `sys_role` (
  `id`         bigint      NOT NULL,
  `role_code`  varchar(64) NOT NULL COMMENT '角色编码，如 SUPER_ADMIN',
  `role_name`  varchar(64) NOT NULL COMMENT '角色名称',
  `remark`     varchar(255)         DEFAULT NULL,
  `created_at` datetime    NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` datetime    NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  `deleted`    tinyint     NOT NULL DEFAULT 0,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_role_code` (`role_code`)
) ENGINE = InnoDB COMMENT ='角色';

-- ------------------------------------------------------------
-- 3. 用户-角色
-- ------------------------------------------------------------
DROP TABLE IF EXISTS `sys_user_role`;
CREATE TABLE `sys_user_role` (
  `id`         bigint   NOT NULL,
  `user_id`    bigint   NOT NULL,
  `role_id`    bigint   NOT NULL,
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_user_role` (`user_id`, `role_id`),
  KEY `idx_role` (`role_id`)
) ENGINE = InnoDB COMMENT ='用户角色关联';

-- ------------------------------------------------------------
-- 4. 权限（菜单 / 按钮 / 接口权限码）
-- ------------------------------------------------------------
DROP TABLE IF EXISTS `sys_permission`;
CREATE TABLE `sys_permission` (
  `id`         bigint       NOT NULL,
  `parent_id`  bigint       NOT NULL DEFAULT 0 COMMENT '父级，0 为顶层',
  `perm_code`  varchar(64)  NOT NULL COMMENT '权限码，如 order:assign',
  `perm_name`  varchar(64)  NOT NULL,
  `perm_type`  varchar(16)  NOT NULL COMMENT 'DIR 目录 / MENU 菜单 / BUTTON 按钮',
  `path`       varchar(128)          DEFAULT NULL COMMENT '前端路由',
  `icon`       varchar(64)           DEFAULT NULL,
  `sort`       int          NOT NULL DEFAULT 0,
  `created_at` datetime     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` datetime     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  `deleted`    tinyint      NOT NULL DEFAULT 0,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_perm_code` (`perm_code`),
  KEY `idx_parent` (`parent_id`)
) ENGINE = InnoDB COMMENT ='权限项';

-- ------------------------------------------------------------
-- 5. 角色-权限
-- ------------------------------------------------------------
DROP TABLE IF EXISTS `sys_role_permission`;
CREATE TABLE `sys_role_permission` (
  `id`            bigint   NOT NULL,
  `role_id`       bigint   NOT NULL,
  `permission_id` bigint   NOT NULL,
  `created_at`    datetime NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_role_perm` (`role_id`, `permission_id`),
  KEY `idx_perm` (`permission_id`)
) ENGINE = InnoDB COMMENT ='角色权限关联';

-- ------------------------------------------------------------
-- 6. 师傅档案
-- ------------------------------------------------------------
DROP TABLE IF EXISTS `technician`;
CREATE TABLE `technician` (
  `id`              bigint       NOT NULL,
  `user_id`         bigint                DEFAULT NULL COMMENT '对应登录账号',
  `tech_no`         varchar(32)  NOT NULL COMMENT '工号',
  `name`            varchar(64)  NOT NULL,
  `phone`           varchar(20)  NOT NULL,
  `city`            varchar(32)  NOT NULL COMMENT '城市',
  `district`        varchar(32)  NOT NULL COMMENT '常驻区域',
  `on_duty`         tinyint      NOT NULL DEFAULT 1 COMMENT '1 在岗 0 休息',
  `score`           decimal(3,2) NOT NULL DEFAULT 5.00 COMMENT '客户评分均值',
  `current_orders`  int          NOT NULL DEFAULT 0 COMMENT '在手未完成工单数',
  `last_lng`        decimal(10,6)         DEFAULT NULL COMMENT '最近上报经度',
  `last_lat`        decimal(10,6)         DEFAULT NULL COMMENT '最近上报纬度',
  `last_report_at`  datetime              DEFAULT NULL,
  `settle_mode`     varchar(16)  NOT NULL DEFAULT 'MONTHLY' COMMENT '结算方式',
  `created_at`      datetime     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at`      datetime     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  `deleted`         tinyint      NOT NULL DEFAULT 0,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_tech_no` (`tech_no`),
  KEY `idx_city_area` (`city`, `district`, `on_duty`),
  KEY `idx_user` (`user_id`)
) ENGINE = InnoDB COMMENT ='师傅档案';

-- ------------------------------------------------------------
-- 7. 师傅技能
-- ------------------------------------------------------------
DROP TABLE IF EXISTS `technician_skill`;
CREATE TABLE `technician_skill` (
  `id`            bigint       NOT NULL,
  `technician_id` bigint       NOT NULL,
  `skill_code`    varchar(32)  NOT NULL COMMENT '技能编码，如 WATER_PURIFIER_INSTALL',
  `skill_name`    varchar(64)  NOT NULL,
  `level`         tinyint      NOT NULL DEFAULT 3 COMMENT '1~5 熟练度',
  `created_at`    datetime     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_tech_skill` (`technician_id`, `skill_code`),
  KEY `idx_skill` (`skill_code`)
) ENGINE = InnoDB COMMENT ='师傅技能';

-- ------------------------------------------------------------
-- 8. 工单
-- ------------------------------------------------------------
DROP TABLE IF EXISTS `work_order`;
CREATE TABLE `work_order` (
  `id`                  bigint        NOT NULL,
  `order_no`            varchar(32)   NOT NULL COMMENT '工单号 WO+日期+序号',
  `customer_name`       varchar(64)   NOT NULL,
  `customer_phone`      varchar(20)   NOT NULL,
  `city`                varchar(32)   NOT NULL,
  `district`            varchar(32)   NOT NULL,
  `address`             varchar(255)  NOT NULL COMMENT '详细地址',
  `lng`                 decimal(10,6) NOT NULL COMMENT '地址经度（与服务地址比对）',
  `lat`                 decimal(10,6) NOT NULL,
  `product_type`        varchar(32)   NOT NULL COMMENT '产品类型',
  `service_type`        varchar(32)   NOT NULL COMMENT '安装/维修/保养',
  `require_time`        datetime               DEFAULT NULL COMMENT '客户期望时间',
  `remark`              varchar(500)           DEFAULT NULL,
  `status`              varchar(24)   NOT NULL DEFAULT 'WAIT_DISPATCH' COMMENT '七态：WAIT_DISPATCH/DISPATCHED/ACCEPTED/ON_THE_WAY/IN_SERVICE/COMPLETED/REVISITED，旁路 CANCELLED',
  `technician_id`       bigint                 DEFAULT NULL COMMENT '当前指派师傅',
  `dispatch_count`      int           NOT NULL DEFAULT 0 COMMENT '改派次数',
  `door_fee`            decimal(12,2) NOT NULL DEFAULT 0.00 COMMENT '上门费',
  `material_fee`        decimal(12,2) NOT NULL DEFAULT 0.00 COMMENT '材料费',
  `total_fee`           decimal(12,2) NOT NULL DEFAULT 0.00 COMMENT '合计',
  `checkin_abnormal`    tinyint       NOT NULL DEFAULT 0 COMMENT '存在异常打卡',
  `evidence_ok`         tinyint       NOT NULL DEFAULT 0 COMMENT '证据是否齐全',
  `dispatched_at`       datetime               DEFAULT NULL,
  `accepted_at`         datetime               DEFAULT NULL,
  `departed_at`         datetime               DEFAULT NULL,
  `arrived_at`          datetime               DEFAULT NULL,
  `finished_at`         datetime               DEFAULT NULL,
  `revisited_at`        datetime               DEFAULT NULL,
  `cancel_reason`       varchar(255)           DEFAULT NULL,
  `created_by`          bigint                 DEFAULT NULL COMMENT '创建人（客服）',
  `created_at`          datetime      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at`          datetime      NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  `deleted`             tinyint       NOT NULL DEFAULT 0,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_order_no` (`order_no`),
  KEY `idx_status_area` (`status`, `city`, `district`),
  KEY `idx_tech_status` (`technician_id`, `status`),
  KEY `idx_created` (`created_at`)
) ENGINE = InnoDB COMMENT ='工单';

-- ------------------------------------------------------------
-- 9. 派工记录（派单 + 改派全部留痕）
-- ------------------------------------------------------------
DROP TABLE IF EXISTS `order_assignment`;
CREATE TABLE `order_assignment` (
  `id`             bigint      NOT NULL,
  `order_id`       bigint      NOT NULL,
  `assign_type`    varchar(16) NOT NULL COMMENT 'AUTO 自动推荐 / MANUAL 手动 / REASSIGN 改派',
  `from_tech_id`   bigint               DEFAULT NULL COMMENT '改派前师傅',
  `to_tech_id`     bigint               DEFAULT NULL COMMENT '指派师傅',
  `score`          decimal(6,2)         DEFAULT NULL COMMENT '推荐分（自动派单时记录）',
  `reason`         varchar(255)         DEFAULT NULL COMMENT '改派原因',
  `operator_id`    bigint      NOT NULL COMMENT '操作人',
  `operator_name`  varchar(64)          DEFAULT NULL,
  `created_at`     datetime    NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_order` (`order_id`, `created_at`),
  KEY `idx_tech` (`to_tech_id`)
) ENGINE = InnoDB COMMENT ='派工记录';

-- ------------------------------------------------------------
-- 10. 状态流转日志
-- ------------------------------------------------------------
DROP TABLE IF EXISTS `order_status_log`;
CREATE TABLE `order_status_log` (
  `id`           bigint      NOT NULL,
  `order_id`     bigint      NOT NULL,
  `from_status`  varchar(24)          DEFAULT NULL COMMENT '原状态，NULL 表示创建',
  `to_status`    varchar(24) NOT NULL,
  `operator_id`  bigint               DEFAULT NULL,
  `operator_name` varchar(64)         DEFAULT NULL,
  `client`       varchar(16) NOT NULL DEFAULT 'ADMIN' COMMENT 'ADMIN 后台 / APP 师傅端 / SYSTEM 定时任务',
  `remark`       varchar(255)         DEFAULT NULL,
  `created_at`   datetime    NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_order` (`order_id`, `created_at`)
) ENGINE = InnoDB COMMENT ='工单状态日志';

-- ------------------------------------------------------------
-- 11. 到场打卡
-- ------------------------------------------------------------
DROP TABLE IF EXISTS `order_checkin`;
CREATE TABLE `order_checkin` (
  `id`               bigint        NOT NULL,
  `order_id`         bigint        NOT NULL,
  `technician_id`    bigint        NOT NULL,
  `checkin_at`       datetime      NOT NULL,
  `lng`              decimal(10,6) NOT NULL,
  `lat`              decimal(10,6) NOT NULL,
  `accuracy_m`       decimal(8,2)           DEFAULT NULL COMMENT '定位精度',
  `address_text`     varchar(255)           DEFAULT NULL,
  `deviation_m`      decimal(10,2) NOT NULL DEFAULT 0.00 COMMENT '服务端计算的偏差米数',
  `status`           varchar(16)   NOT NULL COMMENT 'NORMAL / ABNORMAL',
  `abnormal_reason`  varchar(255)           DEFAULT NULL COMMENT '距离超限/精度过低/疑似模拟定位',
  `photo_url`        varchar(500)           DEFAULT NULL COMMENT '现场照片',
  `device_id`        varchar(128)           DEFAULT NULL,
  `mock_location`    tinyint       NOT NULL DEFAULT 0,
  `audit_status`     varchar(16)   NOT NULL DEFAULT 'NONE' COMMENT 'NONE/PENDING/PASS/REJECT',
  `audit_by`         bigint                 DEFAULT NULL,
  `audit_at`         datetime               DEFAULT NULL,
  `audit_remark`     varchar(255)           DEFAULT NULL,
  `created_at`       datetime      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_order_tech` (`order_id`, `technician_id`),
  KEY `idx_status` (`status`, `audit_status`)
) ENGINE = InnoDB COMMENT ='到场打卡';

-- ------------------------------------------------------------
-- 12. 过程照片
-- ------------------------------------------------------------
DROP TABLE IF EXISTS `order_photo`;
CREATE TABLE `order_photo` (
  `id`              bigint       NOT NULL,
  `order_id`        bigint       NOT NULL,
  `technician_id`   bigint       NOT NULL,
  `photo_type`      varchar(16)  NOT NULL COMMENT 'BEFORE 安装前 / AFTER 安装后 / SITE 现场',
  `url`             varchar(500) NOT NULL,
  `watermark_text`  varchar(500) NOT NULL COMMENT '水印内容：工单号+时间+坐标',
  `shot_at`         datetime              DEFAULT NULL,
  `shot_lng`        decimal(10,6)         DEFAULT NULL,
  `shot_lat`        decimal(10,6)         DEFAULT NULL,
  `created_at`      datetime     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_order_type` (`order_id`, `photo_type`)
) ENGINE = InnoDB COMMENT ='过程照片';

-- ------------------------------------------------------------
-- 13. 客户电子签名
-- ------------------------------------------------------------
DROP TABLE IF EXISTS `order_signature`;
CREATE TABLE `order_signature` (
  `id`          bigint       NOT NULL,
  `order_id`    bigint       NOT NULL,
  `customer_name` varchar(64) NOT NULL COMMENT '签署人姓名',
  `image_url`   varchar(500) NOT NULL COMMENT '签名 PNG',
  `sign_ip`     varchar(64)           DEFAULT NULL,
  `device_id`   varchar(128)          DEFAULT NULL,
  `user_agent`  varchar(255)          DEFAULT NULL,
  `signed_at`   datetime     NOT NULL,
  `created_at`  datetime     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_order` (`order_id`)
) ENGINE = InnoDB COMMENT ='电子签名';

-- ------------------------------------------------------------
-- 14. 配件主数据
-- ------------------------------------------------------------
DROP TABLE IF EXISTS `part`;
CREATE TABLE `part` (
  `id`          bigint        NOT NULL,
  `part_code`   varchar(32)   NOT NULL,
  `part_name`   varchar(64)   NOT NULL,
  `category`    varchar(32)   NOT NULL COMMENT '滤芯/管件/龙头/其他',
  `unit`        varchar(16)   NOT NULL DEFAULT '个',
  `price`       decimal(12,2) NOT NULL DEFAULT 0.00 COMMENT '单价',
  `stock`       int           NOT NULL DEFAULT 0 COMMENT '当前库存',
  `safety_stock` int          NOT NULL DEFAULT 0 COMMENT '安全库存（预警）',
  `version`     int           NOT NULL DEFAULT 0 COMMENT '乐观锁',
  `created_at`  datetime      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at`  datetime      NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  `deleted`     tinyint       NOT NULL DEFAULT 0,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_part_code` (`part_code`)
) ENGINE = InnoDB COMMENT ='配件';

-- ------------------------------------------------------------
-- 15. 配件单据（领用/核销/退库）
-- ------------------------------------------------------------
DROP TABLE IF EXISTS `part_document`;
CREATE TABLE `part_document` (
  `id`             bigint        NOT NULL,
  `doc_no`         varchar(32)   NOT NULL COMMENT 'LY-/HX-/TK- 前缀',
  `doc_type`       varchar(16)   NOT NULL COMMENT 'PICK 领用 / WRITE_OFF 核销 / RETURN 退库',
  `technician_id`  bigint        NOT NULL,
  `order_id`       bigint                 DEFAULT NULL COMMENT '核销必须关联工单',
  `total_amount`   decimal(12,2) NOT NULL DEFAULT 0.00,
  `status`         varchar(16)   NOT NULL DEFAULT 'PENDING' COMMENT 'PENDING/APPROVED/REJECTED',
  `remark`         varchar(255)           DEFAULT NULL,
  `audit_by`       bigint                 DEFAULT NULL,
  `audit_at`       datetime               DEFAULT NULL,
  `audit_remark`   varchar(255)           DEFAULT NULL,
  `created_at`     datetime      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at`     datetime      NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  `deleted`        tinyint       NOT NULL DEFAULT 0,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_doc_no` (`doc_no`),
  KEY `idx_tech_type` (`technician_id`, `doc_type`, `status`),
  KEY `idx_order` (`order_id`)
) ENGINE = InnoDB COMMENT ='配件单据';

-- ------------------------------------------------------------
-- 16. 配件单据明细
-- ------------------------------------------------------------
DROP TABLE IF EXISTS `part_document_item`;
CREATE TABLE `part_document_item` (
  `id`           bigint        NOT NULL,
  `document_id`  bigint        NOT NULL,
  `part_id`      bigint        NOT NULL,
  `part_name`    varchar(64)   NOT NULL COMMENT '快照，防主数据改名',
  `qty`          int           NOT NULL,
  `price`        decimal(12,2) NOT NULL,
  `amount`       decimal(12,2) NOT NULL,
  `created_at`   datetime      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_doc` (`document_id`),
  KEY `idx_part` (`part_id`)
) ENGINE = InnoDB COMMENT ='配件单据明细';

-- ------------------------------------------------------------
-- 17. 库存流水（对账唯一真相）
-- ------------------------------------------------------------
DROP TABLE IF EXISTS `part_stock_log`;
CREATE TABLE `part_stock_log` (
  `id`           bigint       NOT NULL,
  `part_id`      bigint       NOT NULL,
  `change_type`  varchar(16)  NOT NULL COMMENT 'INIT/IN/PICK/WRITE_OFF/RETURN/ADJUST',
  `change_qty`   int          NOT NULL COMMENT '正数入库，负数出库',
  `before_qty`   int          NOT NULL,
  `after_qty`    int          NOT NULL,
  `biz_id`       bigint                DEFAULT NULL COMMENT '单据 id',
  `order_id`     bigint                DEFAULT NULL,
  `operator_id`  bigint                DEFAULT NULL,
  `remark`       varchar(255)          DEFAULT NULL,
  `created_at`   datetime     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_part_time` (`part_id`, `created_at`),
  KEY `idx_biz` (`biz_id`)
) ENGINE = InnoDB COMMENT ='库存流水';

-- ------------------------------------------------------------
-- 18. 收费
-- ------------------------------------------------------------
DROP TABLE IF EXISTS `order_charge`;
CREATE TABLE `order_charge` (
  `id`             bigint        NOT NULL,
  `order_id`       bigint        NOT NULL,
  `technician_id`  bigint        NOT NULL,
  `door_fee`       decimal(12,2) NOT NULL DEFAULT 0.00 COMMENT '上门费',
  `material_fee`   decimal(12,2) NOT NULL DEFAULT 0.00 COMMENT '材料费',
  `total_fee`      decimal(12,2) NOT NULL DEFAULT 0.00,
  `pay_method`     varchar(16)   NOT NULL COMMENT 'SCAN 扫码 / CASH 现金',
  `pay_status`     varchar(16)   NOT NULL DEFAULT 'UNPAID' COMMENT 'UNPAID/PAID',
  `pay_no`         varchar(64)            DEFAULT NULL COMMENT '支付单号',
  `pay_channel`    varchar(16)            DEFAULT NULL COMMENT 'MOCK/WECHAT/ALIPAY',
  `cash_receiver`  varchar(64)            DEFAULT NULL COMMENT '现金收款人',
  `paid_at`        datetime               DEFAULT NULL,
  `remark`         varchar(255)           DEFAULT NULL,
  `created_at`     datetime      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at`     datetime      NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_order` (`order_id`),
  KEY `idx_pay_no` (`pay_no`)
) ENGINE = InnoDB COMMENT ='收费';

-- ------------------------------------------------------------
-- 19. 提成规则
-- ------------------------------------------------------------
DROP TABLE IF EXISTS `commission_rule`;
CREATE TABLE `commission_rule` (
  `id`             bigint       NOT NULL,
  `rule_name`      varchar(64)  NOT NULL,
  `scope`          varchar(16)  NOT NULL DEFAULT 'ALL' COMMENT 'ALL 全部 / CITY 按城市 / TECH 指定师傅',
  `scope_value`    varchar(64)           DEFAULT NULL,
  `calc_mode`      varchar(16)  NOT NULL COMMENT 'PER_ORDER 按单 / PER_ITEM 按项目',
  `project_type`   varchar(32)           DEFAULT NULL COMMENT 'PER_ITEM 时的服务项目',
  `amount_mode`    varchar(16)  NOT NULL COMMENT 'RATE 比例 / FIXED 固定额',
  `rate`           decimal(6,4) NOT NULL DEFAULT 0.0000 COMMENT '比例，0.2 表示 20%',
  `fixed_amount`   decimal(12,2) NOT NULL DEFAULT 0.00,
  `effective_from` date         NOT NULL,
  `effective_to`   date                  DEFAULT NULL,
  `priority`       int          NOT NULL DEFAULT 0,
  `enabled`        tinyint      NOT NULL DEFAULT 1,
  `created_at`     datetime     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at`     datetime     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  `deleted`        tinyint      NOT NULL DEFAULT 0,
  PRIMARY KEY (`id`),
  KEY `idx_effective` (`enabled`, `effective_from`)
) ENGINE = InnoDB COMMENT ='提成规则';

-- ------------------------------------------------------------
-- 20. 月度结算单
-- ------------------------------------------------------------
DROP TABLE IF EXISTS `settlement`;
CREATE TABLE `settlement` (
  `id`              bigint        NOT NULL,
  `settle_month`    char(7)       NOT NULL COMMENT 'yyyy-MM',
  `technician_id`   bigint        NOT NULL,
  `order_count`     int           NOT NULL DEFAULT 0,
  `total_amount`    decimal(12,2) NOT NULL DEFAULT 0.00 COMMENT '工单总额',
  `commission_amount` decimal(12,2) NOT NULL DEFAULT 0.00 COMMENT '应发提成',
  `dispute_count`   int           NOT NULL DEFAULT 0,
  `status`          varchar(16)   NOT NULL DEFAULT 'DRAFT' COMMENT 'DRAFT/CONFIRMED',
  `version`         int           NOT NULL DEFAULT 1,
  `generated_by`    bigint                 DEFAULT NULL,
  `generated_at`    datetime      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at`      datetime      NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_month_tech` (`settle_month`, `technician_id`),
  KEY `idx_month` (`settle_month`)
) ENGINE = InnoDB COMMENT ='月度结算单';

-- ------------------------------------------------------------
-- 21. 结算明细
-- ------------------------------------------------------------
DROP TABLE IF EXISTS `settlement_item`;
CREATE TABLE `settlement_item` (
  `id`                bigint        NOT NULL,
  `settlement_id`     bigint        NOT NULL,
  `order_id`          bigint        NOT NULL,
  `order_no`          varchar(32)   NOT NULL,
  `technician_id`     bigint        NOT NULL,
  `rule_id`           bigint                 DEFAULT NULL,
  `base_amount`       decimal(12,2) NOT NULL DEFAULT 0.00 COMMENT '计费基数',
  `rate`              decimal(6,4)  NOT NULL DEFAULT 0.0000,
  `commission_amount` decimal(12,2) NOT NULL DEFAULT 0.00,
  `dispute_flag`      tinyint       NOT NULL DEFAULT 0,
  `dispute_reason`    varchar(255)           DEFAULT NULL COMMENT '申诉理由',
  `dispute_status`    varchar(16)   NOT NULL DEFAULT 'NONE' COMMENT 'NONE/PENDING/ADJUSTED/REJECTED',
  `original_amount`   decimal(12,2)          DEFAULT NULL,
  `adjusted_amount`   decimal(12,2)          DEFAULT NULL,
  `adjust_by`         bigint                 DEFAULT NULL,
  `adjust_at`         datetime               DEFAULT NULL,
  `adjust_remark`     varchar(255)           DEFAULT NULL,
  `created_at`        datetime      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_settlement` (`settlement_id`),
  KEY `idx_order` (`order_id`)
) ENGINE = InnoDB COMMENT ='结算明细';

-- ------------------------------------------------------------
-- 22. 回访任务
-- ------------------------------------------------------------
DROP TABLE IF EXISTS `revisit`;
CREATE TABLE `revisit` (
  `id`             bigint       NOT NULL,
  `order_id`       bigint       NOT NULL,
  `technician_id`  bigint       NOT NULL,
  `plan_date`      date         NOT NULL COMMENT '计划回访日（完工 T+1）',
  `status`         varchar(16)  NOT NULL DEFAULT 'PENDING' COMMENT 'PENDING/DONE',
  `score`          tinyint               DEFAULT NULL COMMENT '评分 1~5',
  `content`        varchar(500)          DEFAULT NULL COMMENT '回访记录',
  `handler_id`     bigint                DEFAULT NULL,
  `handled_at`     datetime              DEFAULT NULL,
  `created_at`     datetime     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at`     datetime     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_order` (`order_id`),
  KEY `idx_plan_status` (`plan_date`, `status`)
) ENGINE = InnoDB COMMENT ='回访任务';

-- ------------------------------------------------------------
-- 23. 投诉
-- ------------------------------------------------------------
DROP TABLE IF EXISTS `complaint`;
CREATE TABLE `complaint` (
  `id`             bigint       NOT NULL,
  `complaint_no`   varchar(32)  NOT NULL,
  `revisit_id`     bigint                DEFAULT NULL COMMENT '来源回访任务，空为人工登记',
  `order_id`       bigint                DEFAULT NULL COMMENT '关联工单，可追溯',
  `technician_id`  bigint                DEFAULT NULL,
  `customer_name`  varchar(64)           DEFAULT NULL,
  `customer_phone` varchar(20)           DEFAULT NULL,
  `type`           varchar(32)  NOT NULL COMMENT '服务态度/收费争议/服务质量/时效',
  `content`        varchar(500) NOT NULL,
  `status`         varchar(16)  NOT NULL DEFAULT 'PENDING' COMMENT 'PENDING/PROCESSING/RESOLVED/CLOSED',
  `handle_result`  varchar(500)          DEFAULT NULL,
  `handler_id`     bigint                DEFAULT NULL,
  `handled_at`     datetime              DEFAULT NULL,
  `source`         varchar(16)  NOT NULL DEFAULT 'MANUAL' COMMENT 'MANUAL 人工 / REVISIT 回访转入',
  `created_at`     datetime     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at`     datetime     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_complaint_no` (`complaint_no`),
  UNIQUE KEY `uk_revisit` (`revisit_id`),
  KEY `idx_status` (`status`, `created_at`),
  KEY `idx_order` (`order_id`)
) ENGINE = InnoDB COMMENT ='投诉';

-- ------------------------------------------------------------
-- 24. 投诉处理记录（追加式，只插不改）
-- ------------------------------------------------------------
DROP TABLE IF EXISTS `complaint_log`;
CREATE TABLE `complaint_log` (
  `id`            bigint       NOT NULL,
  `complaint_id`  bigint       NOT NULL,
  `from_status`   varchar(16)           DEFAULT NULL,
  `to_status`     varchar(16)  NOT NULL,
  `content`       varchar(500) NOT NULL COMMENT '登记/受理/处理结果/关闭说明',
  `operator_id`   bigint                DEFAULT NULL,
  `operator_name` varchar(64)  NOT NULL,
  `created_at`    datetime     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_complaint_time` (`complaint_id`, `created_at`)
) ENGINE = InnoDB COMMENT ='投诉处理记录';

-- ------------------------------------------------------------
-- 25. 系统配置（阈值、权重、字典）
-- ------------------------------------------------------------
DROP TABLE IF EXISTS `sys_config`;
CREATE TABLE `sys_config` (
  `id`           bigint       NOT NULL,
  `config_key`   varchar(64)  NOT NULL,
  `config_value` varchar(500) NOT NULL,
  `remark`       varchar(255)          DEFAULT NULL,
  `updated_by`   bigint                DEFAULT NULL,
  `updated_at`   datetime     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_config_key` (`config_key`)
) ENGINE = InnoDB COMMENT ='系统配置';

SET FOREIGN_KEY_CHECKS = 1;
