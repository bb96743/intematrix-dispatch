-- ============================================================
-- 初始化数据：账号 / 角色 / 权限 / 师傅 / 配件 / 10 条模拟工单
-- 默认密码（BCrypt）：
--   admin      Admin@123
--   kefu01/02  Kefu@123
--   caiwu01    Caiwu@123
--   师傅账号    Tech@123（用户名即工号 T001…T020）
-- ============================================================
USE `imer_dispatch`;
SET NAMES utf8mb4;

-- ---------------- 角色 ----------------
INSERT INTO `sys_role` (`id`, `role_code`, `role_name`, `remark`) VALUES
  (1, 'SUPER_ADMIN', '超级管理员', '全部权限'),
  (2, 'CS_LEADER',  '客服主管',   '派工、审核、回访投诉、统计'),
  (3, 'CS',         '客服',       '工单、派工、回访'),
  (4, 'FINANCE',    '财务',       '结算、导出、统计'),
  (5, 'TECH',       '师傅',       '师傅端账号');

-- ---------------- 权限项 ----------------
INSERT INTO `sys_permission` (`id`, `parent_id`, `perm_code`, `perm_name`, `perm_type`, `path`, `icon`, `sort`) VALUES
  (10, 0,  'menu.order',      '工单池',     'MENU', '/orders',        'FileTextOutlined', 10),
  (11, 0,  'menu.dispatch',   '派工台',     'MENU', '/dispatch',      'DeploymentUnitOutlined', 20),
  (12, 0,  'menu.tech',       '师傅管理',   'MENU', '/technicians',   'TeamOutlined', 30),
  (13, 0,  'menu.part',       '配件管理',   'MENU', '/parts',         'ToolOutlined', 40),
  (14, 0,  'menu.settle',     '结算管理',   'MENU', '/settlements',   'AccountBookOutlined', 50),
  (15, 0,  'menu.revisit',    '回访管理',   'MENU', '/revisits',      'PhoneOutlined', 60),
  (16, 0,  'menu.complaint',  '投诉管理',   'MENU', '/complaints',    'WarningOutlined', 70),
  (17, 0,  'menu.stats',      '统计看板',   'MENU', '/stats',         'BarChartOutlined', 80),
  (18, 0,  'menu.system',     '系统管理',   'DIR',  '/system',        'SettingOutlined', 90),

  (101, 10, 'order:view',      '查看工单',   'BUTTON', NULL, NULL, 101),
  (102, 10, 'order:create',    '新建工单',   'BUTTON', NULL, NULL, 102),
  (103, 10, 'order:cancel',    '取消工单',   'BUTTON', NULL, NULL, 103),
  (104, 11, 'order:assign',    '派单',       'BUTTON', NULL, NULL, 104),
  (105, 11, 'order:reassign',  '改派',       'BUTTON', NULL, NULL, 105),
  (106, 10, 'order:audit_checkin', '异常打卡审核', 'BUTTON', NULL, NULL, 106),

  (111, 12, 'tech:view',       '查看师傅',   'BUTTON', NULL, NULL, 111),
  (112, 12, 'tech:edit',       '维护师傅',   'BUTTON', NULL, NULL, 112),

  (121, 13, 'part:view',       '查看配件',   'BUTTON', NULL, NULL, 121),
  (122, 13, 'part:edit',       '维护配件',   'BUTTON', NULL, NULL, 122),
  (123, 13, 'part:audit',      '配件单据审核', 'BUTTON', NULL, NULL, 123),

  (131, 14, 'settle:view',     '查看结算',   'BUTTON', NULL, NULL, 131),
  (132, 14, 'settle:generate', '生成结算',   'BUTTON', NULL, NULL, 132),
  (133, 14, 'settle:export',   '导出结算',   'BUTTON', NULL, NULL, 133),
  (134, 14, 'settle:dispute',  '处理申诉',   'BUTTON', NULL, NULL, 134),

  (141, 15, 'revisit:view',    '查看回访',   'BUTTON', NULL, NULL, 141),
  (142, 15, 'revisit:handle',  '回访录入',   'BUTTON', NULL, NULL, 142),

  (151, 16, 'complaint:view',  '查看投诉',   'BUTTON', NULL, NULL, 151),
  (152, 16, 'complaint:handle','处理投诉',   'BUTTON', NULL, NULL, 152),

  (161, 17, 'stats:view',      '查看统计',   'BUTTON', NULL, NULL, 161),

  (171, 18, 'system:user',     '账号管理',   'MENU',  '/system/users',  NULL, 171),
  (172, 18, 'system:role',     '角色权限',   'MENU',  '/system/roles',  NULL, 172),
  (173, 18, 'system:config',   '系统配置',   'MENU',  '/system/configs',NULL, 173);

-- 超管：全部权限；客服主管：除系统管理外；客服：工单/派工/配件/回访/投诉；财务：结算/统计
INSERT INTO `sys_role_permission` (`id`, `role_id`, `permission_id`)
  SELECT 100000 + p.`id`, 1, p.`id` FROM `sys_permission` p;

INSERT INTO `sys_role_permission` (`id`, `role_id`, `permission_id`)
  SELECT 200000 + p.`id`, 2, p.`id` FROM `sys_permission` p
  WHERE p.`perm_code` NOT LIKE 'system:%' AND p.`id` <> 18 AND p.`id` <> 173;

INSERT INTO `sys_role_permission` (`id`, `role_id`, `permission_id`)
  SELECT 300000 + p.`id`, 3, p.`id` FROM `sys_permission` p
  WHERE p.`perm_code` IN ('menu.order','menu.dispatch','menu.tech','menu.part','menu.revisit','menu.complaint',
        'order:view','order:create','order:cancel','order:assign','order:reassign','order:audit_checkin',
        'tech:view','part:view','part:edit','part:audit','revisit:view','revisit:handle','complaint:view','complaint:handle');

INSERT INTO `sys_role_permission` (`id`, `role_id`, `permission_id`)
  SELECT 400000 + p.`id`, 4, p.`id` FROM `sys_permission` p
  WHERE p.`perm_code` IN ('menu.settle','menu.stats','settle:view','settle:generate','settle:export',
        'settle:dispute','stats:view','menu.order','order:view');

-- ---------------- 后台账号 ----------------
INSERT INTO `sys_user` (`id`, `username`, `password`, `real_name`, `phone`, `user_type`, `status`) VALUES
  (1001, 'admin',   '$2a$10$bcpFpscPyfxbEBBC1YmSJ.Vg9hhSWRgj6Bx72pTc6OldU1CaqVbzm', '系统管理员', '13800000001', 'ADMIN', 1),
  (1002, 'kefu01',  '$2a$10$bx6cVypwf6R0gAuhAgm/FewVQ.IhhWdcVMr.IhXBafusz//2lsmLi', '张客服',     '13800000002', 'ADMIN', 1),
  (1003, 'caiwu01', '$2a$10$nQUEQM6alytI98SPNzZbN.rvo0e1Gg7zJhUlaycFj1OqETNTIGrBm', '李财务',     '13800000003', 'ADMIN', 1),
  (1004, 'kefu02',  '$2a$10$bx6cVypwf6R0gAuhAgm/FewVQ.IhhWdcVMr.IhXBafusz//2lsmLi', '王客服',     '13800000004', 'ADMIN', 1);

INSERT INTO `sys_user_role` (`id`, `user_id`, `role_id`) VALUES
  (1101, 1001, 1),
  (1102, 1002, 2),
  (1103, 1003, 4),
  (1104, 1004, 3);

-- ---------------- 师傅（20 人，3 个城市）----------------
INSERT INTO `sys_user` (`id`, `username`, `password`, `real_name`, `phone`, `user_type`, `status`) VALUES
  (2001, 'T001', '$2a$10$ntIecAsRIe95Caw5WiR3HOGQDug2y6qXGThPwZQYqUW8sFkZqlkH.', '陈建国', '13900000001', 'TECH', 1),
  (2002, 'T002', '$2a$10$ntIecAsRIe95Caw5WiR3HOGQDug2y6qXGThPwZQYqUW8sFkZqlkH.', '刘海涛', '13900000002', 'TECH', 1),
  (2003, 'T003', '$2a$10$ntIecAsRIe95Caw5WiR3HOGQDug2y6qXGThPwZQYqUW8sFkZqlkH.', '王强',   '13900000003', 'TECH', 1),
  (2004, 'T004', '$2a$10$ntIecAsRIe95Caw5WiR3HOGQDug2y6qXGThPwZQYqUW8sFkZqlkH.', '赵磊',   '13900000004', 'TECH', 1),
  (2005, 'T005', '$2a$10$ntIecAsRIe95Caw5WiR3HOGQDug2y6qXGThPwZQYqUW8sFkZqlkH.', '孙浩',   '13900000005', 'TECH', 1),
  (2006, 'T006', '$2a$10$ntIecAsRIe95Caw5WiR3HOGQDug2y6qXGThPwZQYqUW8sFkZqlkH.', '周文',   '13900000006', 'TECH', 1),
  (2007, 'T007', '$2a$10$ntIecAsRIe95Caw5WiR3HOGQDug2y6qXGThPwZQYqUW8sFkZqlkH.', '吴斌',   '13900000007', 'TECH', 1),
  (2008, 'T008', '$2a$10$ntIecAsRIe95Caw5WiR3HOGQDug2y6qXGThPwZQYqUW8sFkZqlkH.', '郑鹏',   '13900000008', 'TECH', 1),
  (2009, 'T009', '$2a$10$ntIecAsRIe95Caw5WiR3HOGQDug2y6qXGThPwZQYqUW8sFkZqlkH.', '黄勇',   '13900000009', 'TECH', 1),
  (2010, 'T010', '$2a$10$ntIecAsRIe95Caw5WiR3HOGQDug2y6qXGThPwZQYqUW8sFkZqlkH.', '徐亮',   '13900000010', 'TECH', 1),
  (2011, 'T011', '$2a$10$ntIecAsRIe95Caw5WiR3HOGQDug2y6qXGThPwZQYqUW8sFkZqlkH.', '马涛',   '13900000011', 'TECH', 1),
  (2012, 'T012', '$2a$10$ntIecAsRIe95Caw5WiR3HOGQDug2y6qXGThPwZQYqUW8sFkZqlkH.', '朱峰',   '13900000012', 'TECH', 1),
  (2013, 'T013', '$2a$10$ntIecAsRIe95Caw5WiR3HOGQDug2y6qXGThPwZQYqUW8sFkZqlkH.', '胡军',   '13900000013', 'TECH', 1),
  (2014, 'T014', '$2a$10$ntIecAsRIe95Caw5WiR3HOGQDug2y6qXGThPwZQYqUW8sFkZqlkH.', '郭凯',   '13900000014', 'TECH', 1),
  (2015, 'T015', '$2a$10$ntIecAsRIe95Caw5WiR3HOGQDug2y6qXGThPwZQYqUW8sFkZqlkH.', '林涛',   '13900000015', 'TECH', 1),
  (2016, 'T016', '$2a$10$ntIecAsRIe95Caw5WiR3HOGQDug2y6qXGThPwZQYqUW8sFkZqlkH.', '何军',   '13900000016', 'TECH', 1),
  (2017, 'T017', '$2a$10$ntIecAsRIe95Caw5WiR3HOGQDug2y6qXGThPwZQYqUW8sFkZqlkH.', '罗斌',   '13900000017', 'TECH', 1),
  (2018, 'T018', '$2a$10$ntIecAsRIe95Caw5WiR3HOGQDug2y6qXGThPwZQYqUW8sFkZqlkH.', '梁伟',   '13900000018', 'TECH', 1),
  (2019, 'T019', '$2a$10$ntIecAsRIe95Caw5WiR3HOGQDug2y6qXGThPwZQYqUW8sFkZqlkH.', '宋磊',   '13900000019', 'TECH', 1),
  (2020, 'T020', '$2a$10$ntIecAsRIe95Caw5WiR3HOGQDug2y6qXGThPwZQYqUW8sFkZqlkH.', '唐勇',   '13900000020', 'TECH', 1);

INSERT INTO `technician` (`id`, `user_id`, `tech_no`, `name`, `phone`, `city`, `district`, `on_duty`, `score`, `current_orders`, `last_lng`, `last_lat`, `settle_mode`) VALUES
  (3001, 2001, 'T001', '陈建国', '13900000001', '武汉', '洪山区',   1, 4.90, 2, 114.360100, 30.505300, 'MONTHLY'),
  (3002, 2002, 'T002', '刘海涛', '13900000002', '武汉', '洪山区',   1, 4.70, 1, 114.345600, 30.512000, 'MONTHLY'),
  (3003, 2003, 'T003', '王强',   '13900000003', '武汉', '武昌区',   1, 4.80, 0, 114.316200, 30.548700, 'MONTHLY'),
  (3004, 2004, 'T004', '赵磊',   '13900000004', '武汉', '武昌区',   1, 4.60, 3, 114.305100, 30.552100, 'MONTHLY'),
  (3005, 2005, 'T005', '孙浩',   '13900000005', '武汉', '江汉区',   1, 4.50, 1, 114.270500, 30.601300, 'MONTHLY'),
  (3006, 2006, 'T006', '周文',   '13900000006', '武汉', '江汉区',   1, 4.95, 0, 114.283300, 30.597800, 'MONTHLY'),
  (3007, 2007, 'T007', '吴斌',   '13900000007', '武汉', '汉阳区',   1, 4.30, 2, 114.225100, 30.550300, 'MONTHLY'),
  (3008, 2008, 'T008', '郑鹏',   '13900000008', '武汉', '汉阳区',   0, 4.40, 0, NULL, NULL, 'MONTHLY'),
  (3009, 2009, 'T009', '黄勇',   '13900000009', '长沙', '岳麓区',   1, 4.85, 1, 112.931700, 28.235200, 'MONTHLY'),
  (3010, 2010, 'T010', '徐亮',   '13900000010', '长沙', '岳麓区',   1, 4.55, 0, 112.945800, 28.228900, 'MONTHLY'),
  (3011, 2011, 'T011', '马涛',   '13900000011', '长沙', '雨花区',   1, 4.75, 2, 113.024500, 28.132100, 'MONTHLY'),
  (3012, 2012, 'T012', '朱峰',   '13900000012', '长沙', '雨花区',   1, 4.20, 1, 113.010300, 28.125100, 'MONTHLY'),
  (3013, 2013, 'T013', '胡军',   '13900000013', '长沙', '芙蓉区',   1, 4.65, 0, 113.024100, 28.189200, 'MONTHLY'),
  (3014, 2014, 'T014', '郭凯',   '13900000014', '南昌', '红谷滩区', 1, 4.80, 1, 115.871200, 28.690300, 'MONTHLY'),
  (3015, 2015, 'T015', '林涛',   '13900000015', '南昌', '红谷滩区', 1, 4.35, 2, 115.860100, 28.683100, 'MONTHLY'),
  (3016, 2016, 'T016', '何军',   '13900000016', '南昌', '西湖区',   1, 4.70, 0, 115.883200, 28.668900, 'MONTHLY'),
  (3017, 2017, 'T017', '罗斌',   '13900000017', '南昌', '西湖区',   1, 4.50, 1, 115.890500, 28.661200, 'MONTHLY'),
  (3018, 2018, 'T018', '梁伟',   '13900000018', '南昌', '青山湖区', 1, 4.60, 0, 115.950100, 28.689100, 'MONTHLY'),
  (3019, 2019, 'T019', '宋磊',   '13900000019', '武汉', '东湖高新区', 1, 4.75, 1, 114.418300, 30.472100, 'MONTHLY'),
  (3020, 2020, 'T020', '唐勇',   '13900000020', '武汉', '东湖高新区', 0, 4.15, 0, NULL, NULL, 'MONTHLY');

-- 技能：净水器安装/净水器维修/家电安装/家电维修
INSERT INTO `technician_skill` (`id`, `technician_id`, `skill_code`, `skill_name`, `level`) VALUES
  (3101, 3001, 'WATER_PURIFIER_INSTALL', '净水器安装', 5), (3102, 3001, 'WATER_PURIFIER_REPAIR', '净水器维修', 4),
  (3103, 3002, 'WATER_PURIFIER_INSTALL', '净水器安装', 4), (3104, 3002, 'APPLIANCE_INSTALL', '家电安装', 3),
  (3105, 3003, 'WATER_PURIFIER_INSTALL', '净水器安装', 5), (3106, 3003, 'WATER_PURIFIER_REPAIR', '净水器维修', 5),
  (3107, 3004, 'APPLIANCE_REPAIR', '家电维修', 4),        (3108, 3004, 'APPLIANCE_INSTALL', '家电安装', 4),
  (3109, 3005, 'WATER_PURIFIER_INSTALL', '净水器安装', 3),
  (3110, 3006, 'WATER_PURIFIER_INSTALL', '净水器安装', 5), (3111, 3006, 'WATER_PURIFIER_REPAIR', '净水器维修', 5),
  (3112, 3007, 'APPLIANCE_REPAIR', '家电维修', 5),
  (3113, 3008, 'APPLIANCE_INSTALL', '家电安装', 3),
  (3114, 3009, 'WATER_PURIFIER_INSTALL', '净水器安装', 4), (3115, 3009, 'WATER_PURIFIER_REPAIR', '净水器维修', 4),
  (3116, 3010, 'APPLIANCE_INSTALL', '家电安装', 4),
  (3117, 3011, 'WATER_PURIFIER_INSTALL', '净水器安装', 5),
  (3118, 3012, 'APPLIANCE_REPAIR', '家电维修', 3),
  (3119, 3013, 'WATER_PURIFIER_REPAIR', '净水器维修', 4), (3120, 3013, 'APPLIANCE_REPAIR', '家电维修', 3),
  (3121, 3014, 'WATER_PURIFIER_INSTALL', '净水器安装', 5),
  (3122, 3015, 'APPLIANCE_INSTALL', '家电安装', 4),
  (3123, 3016, 'WATER_PURIFIER_INSTALL', '净水器安装', 4), (3124, 3016, 'WATER_PURIFIER_REPAIR', '净水器维修', 4),
  (3125, 3017, 'APPLIANCE_REPAIR', '家电维修', 4),
  (3126, 3018, 'APPLIANCE_INSTALL', '家电安装', 3),
  (3127, 3019, 'WATER_PURIFIER_INSTALL', '净水器安装', 5), (3128, 3019, 'WATER_PURIFIER_REPAIR', '净水器维修', 3),
  (3129, 3020, 'APPLIANCE_INSTALL', '家电安装', 2);

-- ---------------- 配件 ----------------
INSERT INTO `part` (`id`, `part_code`, `part_name`, `category`, `unit`, `price`, `stock`, `safety_stock`) VALUES
  (4001, 'P-PP-10',  'PP 棉滤芯 10寸',      '滤芯', '个', 25.00,  120, 20),
  (4002, 'P-CTO-10', '压缩活性炭滤芯',       '滤芯', '个', 38.00,  100, 20),
  (4003, 'P-RO-75',  'RO 反渗透膜 75G',      '滤芯', '个', 128.00, 60,  10),
  (4004, 'P-T33',    'T33 后置活性炭',       '滤芯', '个', 45.00,  80,  15),
  (4005, 'P-TAP-A',  '不锈钢净水龙头 A 型',   '龙头', '个', 88.00,  40,  8),
  (4006, 'P-VALVE',  '三通角阀',             '管件', '个', 32.00,  150, 30),
  (4007, 'P-PE-2',   'PE 水管 2 分',         '管件', '米', 4.50,   500, 100),
  (4008, 'P-PE-3',   'PE 水管 3 分',         '管件', '米', 5.50,   400, 100),
  (4009, 'P-BRK',    '净水器安装支架',        '其他', '套', 45.00,  50,  10),
  (4010, 'P-BRKT',   '空调挂机支架 1.5P',     '其他', '套', 65.00,  30,  6),
  (4011, 'P-PUMP',   '净水器增压泵',          '其他', '个', 180.00, 20,  5),
  (4012, 'P-HOSE',   '洗衣机进水管 1.5m',     '管件', '根', 28.00,  60,  10),
  (4013, 'P-FILTER', '热水器滤芯',            '滤芯', '个', 68.00,  25,  5),
  (4014, 'P-SEAL',   '密封圈套装',            '其他', '套', 12.00,  200, 40),
  (4015, 'P-TAPE',   '生料带',                '其他', '卷', 3.00,   300, 60);

INSERT INTO `part_stock_log` (`id`, `part_id`, `change_type`, `change_qty`, `before_qty`, `after_qty`, `operator_id`, `remark`)
  SELECT 4100 + p.`id`, p.`id`, 'INIT', p.`stock`, 0, p.`stock`, 1001, '期初导入' FROM `part` p;

-- ---------------- 10 条模拟工单 ----------------
INSERT INTO `work_order`
  (`id`, `order_no`, `customer_name`, `customer_phone`, `city`, `district`, `address`, `lng`, `lat`,
   `product_type`, `service_type`, `require_time`, `remark`, `status`, `technician_id`, `dispatch_count`,
   `door_fee`, `material_fee`, `total_fee`, `checkin_abnormal`, `evidence_ok`,
   `dispatched_at`, `accepted_at`, `departed_at`, `arrived_at`, `finished_at`, `revisited_at`, `created_by`, `created_at`) VALUES
  (5001, 'WO20261125001', '刘女士', '13711110001', '武汉', '洪山区', '武汉市洪山区珞喻路 152 号 A 栋 2 单元 1803', 114.361200, 30.506100,
   '净水器', '安装', '2026-11-26 09:00:00', '厨下安装，需提前联系物业', 'WAIT_DISPATCH', NULL, 0,
   50.00, 0.00, 0.00, 0, 0, NULL, NULL, NULL, NULL, NULL, NULL, 1002, '2026-11-25 09:12:00'),

  (5002, 'WO20261125002', '陈先生', '13711110002', '武汉', '武昌区', '武汉市武昌区中南路 99 号 3 栋 801', 114.315500, 30.549200,
   '净水器', '维修', '2026-11-26 14:00:00', '出水变小，怀疑滤芯堵塞', 'WAIT_DISPATCH', NULL, 0,
   50.00, 0.00, 0.00, 0, 0, NULL, NULL, NULL, NULL, NULL, NULL, 1002, '2026-11-25 10:05:00'),

  (5003, 'WO20261124001', '王女士', '13711110003', '武汉', '江汉区', '武汉市江汉区解放大道 688 号 12 楼 1203', 114.271800, 30.602100,
   '净水器', '安装', '2026-11-25 10:00:00', '已购整机，含龙头更换', 'DISPATCHED', 3006, 1,
   50.00, 0.00, 0.00, 0, 0, '2026-11-24 18:20:00', NULL, NULL, NULL, NULL, NULL, 1002, '2026-11-24 15:30:00'),

  (5004, 'WO20261124002', '赵先生', '13711110004', '长沙', '岳麓区', '长沙市岳麓区麓山南路 32 号 5 栋 602', 112.930100, 28.236100,
   '空调', '维修', '2026-11-25 15:00:00', '外机不启动', 'DISPATCHED', 3009, 1,
   60.00, 0.00, 0.00, 0, 0, '2026-11-24 19:40:00', NULL, NULL, NULL, NULL, NULL, 1004, '2026-11-24 16:10:00'),

  (5005, 'WO20261124003', '孙女士', '13711110005', '武汉', '汉阳区', '武汉市汉阳区龙阳大道 108 号 2 栋 1502', 114.226300, 30.551200,
   '净水器', '维修', '2026-11-25 09:30:00', '漏水', 'ACCEPTED', 3007, 1,
   50.00, 0.00, 0.00, 0, 0, '2026-11-23 20:10:00', '2026-11-23 20:35:00', NULL, NULL, NULL, NULL, 1002, '2026-11-23 19:50:00'),

  (5006, 'WO20261124004', '周先生', '13711110006', '南昌', '红谷滩区', '南昌市红谷滩区凤凰中大道 1555 号 8 栋 1101', 115.872100, 28.691200,
   '热水器', '安装', '2026-11-25 11:00:00', '新房安装', 'ON_THE_WAY', 3014, 1,
   60.00, 0.00, 0.00, 0, 0, '2026-11-24 09:10:00', '2026-11-24 09:25:00', '2026-11-25 08:40:00', NULL, NULL, NULL, 1004, '2026-11-24 08:50:00'),

  (5007, 'WO20261123001', '吴女士', '13711110007', '武汉', '东湖高新区', '武汉市东湖高新区关山大道 355 号 6 栋 903', 114.419200, 30.473100,
   '净水器', '安装', '2026-11-24 14:00:00', '含前置过滤器', 'IN_SERVICE', 3019, 1,
   50.00, 0.00, 0.00, 1, 0, '2026-11-22 17:00:00', '2026-11-22 17:20:00', '2026-11-24 13:20:00', '2026-11-24 14:05:00', NULL, NULL, 1002, '2026-11-22 16:30:00'),

  (5008, 'WO20261120001', '郑先生', '13711110008', '武汉', '武昌区', '武汉市武昌区丁字桥路 66 号 1 栋 402', 114.320100, 30.541100,
   '净水器', '维修', '2026-11-21 10:00:00', '更换 RO 膜', 'COMPLETED', 3003, 1,
   50.00, 128.00, 178.00, 0, 1, '2026-11-20 11:00:00', '2026-11-20 11:20:00', '2026-11-21 09:30:00', '2026-11-21 09:55:00', '2026-11-21 11:20:00', NULL, 1002, '2026-11-20 10:30:00'),

  (5009, 'WO20261118001', '冯女士', '13711110009', '长沙', '雨花区', '长沙市雨花区韶山南路 258 号 9 栋 1201', 113.025100, 28.133200,
   '洗衣机', '安装', '2026-11-19 09:00:00', '阳台安装，需接长进水管', 'COMPLETED', 3011, 1,
   60.00, 28.00, 88.00, 0, 1, '2026-11-18 14:00:00', '2026-11-18 14:15:00', '2026-11-19 08:30:00', '2026-11-19 08:55:00', '2026-11-19 10:00:00', NULL, 1004, '2026-11-18 13:30:00'),

  (5010, 'WO20261115001', '许先生', '13711110010', '武汉', '洪山区', '武汉市洪山区雄楚大道 666 号 3 栋 701', 114.352100, 30.511200,
   '净水器', '安装', '2026-11-16 15:00:00', '已回访，客户满意', 'REVISITED', 3001, 1,
   50.00, 45.00, 95.00, 0, 1, '2026-11-15 10:00:00', '2026-11-15 10:20:00', '2026-11-16 14:20:00', '2026-11-16 14:55:00', '2026-11-16 16:10:00', '2026-11-17 10:30:00', 1002, '2026-11-15 09:30:00');

-- 状态日志（关键节点，保证时间轴可追溯）
INSERT INTO `order_status_log` (`id`, `order_id`, `from_status`, `to_status`, `operator_id`, `operator_name`, `client`, `remark`, `created_at`) VALUES
  (5101, 5001, NULL, 'WAIT_DISPATCH', 1002, '张客服', 'ADMIN', '创建工单', '2026-11-25 09:12:00'),
  (5102, 5002, NULL, 'WAIT_DISPATCH', 1002, '张客服', 'ADMIN', '创建工单', '2026-11-25 10:05:00'),
  (5103, 5003, NULL, 'WAIT_DISPATCH', 1002, '张客服', 'ADMIN', '创建工单', '2026-11-24 15:30:00'),
  (5104, 5003, 'WAIT_DISPATCH', 'DISPATCHED', 1002, '张客服', 'ADMIN', '智能推荐派单', '2026-11-24 18:20:00'),
  (5105, 5005, NULL, 'WAIT_DISPATCH', 1002, '张客服', 'ADMIN', '创建工单', '2026-11-23 19:50:00'),
  (5106, 5005, 'WAIT_DISPATCH', 'DISPATCHED', 1002, '张客服', 'ADMIN', '手动指派', '2026-11-23 20:10:00'),
  (5107, 5005, 'DISPATCHED', 'ACCEPTED', 2007, '吴斌', 'APP', '师傅接单', '2026-11-23 20:35:00'),
  (5108, 5006, NULL, 'WAIT_DISPATCH', 1004, '王客服', 'ADMIN', '创建工单', '2026-11-24 08:50:00'),
  (5109, 5006, 'WAIT_DISPATCH', 'DISPATCHED', 1004, '王客服', 'ADMIN', '智能推荐派单', '2026-11-24 09:10:00'),
  (5110, 5006, 'DISPATCHED', 'ACCEPTED', 2014, '郭凯', 'APP', '师傅接单', '2026-11-24 09:25:00'),
  (5111, 5006, 'ACCEPTED', 'ON_THE_WAY', 2014, '郭凯', 'APP', '师傅出发', '2026-11-25 08:40:00'),
  (5112, 5007, 'ON_THE_WAY', 'IN_SERVICE', 2019, '宋磊', 'APP', '到场打卡（异常，客服已放行）', '2026-11-24 14:05:00'),
  (5113, 5008, 'IN_SERVICE', 'COMPLETED', 2003, '王强', 'APP', '完工：照片2张+签名+收费', '2026-11-21 11:20:00'),
  (5114, 5009, 'IN_SERVICE', 'COMPLETED', 3011, '马涛', 'APP', '完工：照片2张+签名+收费', '2026-11-19 10:00:00'),
  (5115, 5010, 'COMPLETED', 'REVISITED', 1002, '张客服', 'ADMIN', 'T+1 回访完成，客户评分 5', '2026-11-17 10:30:00');

-- 派工记录
INSERT INTO `order_assignment` (`id`, `order_id`, `assign_type`, `from_tech_id`, `to_tech_id`, `score`, `reason`, `operator_id`, `operator_name`, `created_at`) VALUES
  (5201, 5003, 'AUTO',   NULL, 3006, 92.50, NULL, 1002, '张客服', '2026-11-24 18:20:00'),
  (5202, 5004, 'AUTO',   NULL, 3009, 88.00, NULL, 1004, '王客服', '2026-11-24 19:40:00'),
  (5203, 5005, 'MANUAL', NULL, 3007, NULL,  NULL, 1002, '张客服', '2026-11-23 20:10:00'),
  (5204, 5006, 'AUTO',   NULL, 3014, 90.20, NULL, 1004, '王客服', '2026-11-24 09:10:00'),
  (5205, 5007, 'REASSIGN', 3004, 3019, NULL, '原师傅临时请假，转派同区师傅', 1002, '张客服', '2026-11-22 17:00:00'),
  (5206, 5008, 'AUTO',   NULL, 3003, 94.10, NULL, 1002, '张客服', '2026-11-20 11:00:00'),
  (5207, 5009, 'AUTO',   NULL, 3011, 86.70, NULL, 1004, '王客服', '2026-11-18 14:00:00'),
  (5208, 5010, 'AUTO',   NULL, 3001, 95.30, NULL, 1002, '张客服', '2026-11-15 10:00:00');

-- 异常打卡示例（5007：偏差 1.8km，客服已放行）
INSERT INTO `order_checkin` (`id`, `order_id`, `technician_id`, `checkin_at`, `lng`, `lat`, `accuracy_m`, `address_text`, `deviation_m`, `status`, `abnormal_reason`, `photo_url`, `device_id`, `mock_location`, `audit_status`, `audit_by`, `audit_at`, `audit_remark`) VALUES
  (5301, 5007, 3019, '2026-11-24 14:05:00', 114.435000, 30.471200, 25.00, '武汉市东湖高新区关山大道附近',
   1802.35, 'ABNORMAL', '定位与工单地址偏差 1802 米，超过 500 米阈值', '/files/demo/checkin-5007.jpg', 'demo-device-01', 0,
   'PASS', 1002, '2026-11-24 14:12:00', '师傅反馈导航定位于小区东门，人工核实已到场'),
  (5302, 5008, 3003, '2026-11-21 09:52:00', 114.320300, 30.541300, 18.00, '武汉市武昌区丁字桥路 66 号附近',
   28.50, 'NORMAL', NULL, '/files/demo/checkin-5008.jpg', 'demo-device-02', 0,
   'NONE', NULL, NULL, NULL),
  (5303, 5009, 3011, '2026-11-19 08:52:00', 113.025300, 28.133300, 22.00, '长沙市雨花区韶山南路 258 号附近',
   41.20, 'NORMAL', NULL, '/files/demo/checkin-5009.jpg', 'demo-device-03', 0,
   'NONE', NULL, NULL, NULL),
  (5304, 5010, 3001, '2026-11-16 14:52:00', 114.352200, 30.511300, 16.00, '武汉市洪山区雄楚大道 666 号附近',
   23.40, 'NORMAL', NULL, '/files/demo/checkin-5010.jpg', 'demo-device-04', 0,
   'NONE', NULL, NULL, NULL);

-- 过程照片与签名（已完成工单）
INSERT INTO `order_photo` (`id`, `order_id`, `technician_id`, `photo_type`, `url`, `watermark_text`, `shot_at`, `shot_lng`, `shot_lat`) VALUES
  (5401, 5008, 3003, 'BEFORE', '/files/demo/5008-before.jpg', 'WO20261120001 2026-11-21 10:08 武汉市武昌区丁字桥路 66 号 1 栋 402', '2026-11-21 10:08:00', 114.320100, 30.541100),
  (5402, 5008, 3003, 'AFTER',  '/files/demo/5008-after.jpg',  'WO20261120001 2026-11-21 11:05 武汉市武昌区丁字桥路 66 号 1 栋 402', '2026-11-21 11:05:00', 114.320100, 30.541100),
  (5403, 5009, 3011, 'BEFORE', '/files/demo/5009-before.jpg', 'WO20261118001 2026-11-19 09:15 长沙市雨花区韶山南路 258 号 9 栋 1201', '2026-11-19 09:15:00', 113.025100, 28.133200),
  (5404, 5009, 3011, 'AFTER',  '/files/demo/5009-after.jpg',  'WO20261118001 2026-11-19 09:55 长沙市雨花区韶山南路 258 号 9 栋 1201', '2026-11-19 09:55:00', 113.025100, 28.133200),
  (5405, 5010, 3001, 'BEFORE', '/files/demo/5010-before.jpg', 'WO20261115001 2026-11-16 14:58 武汉市洪山区雄楚大道 666 号 3 栋 701', '2026-11-16 14:58:00', 114.352100, 30.511200),
  (5406, 5010, 3001, 'AFTER',  '/files/demo/5010-after.jpg',  'WO20261115001 2026-11-16 15:55 武汉市洪山区雄楚大道 666 号 3 栋 701', '2026-11-16 15:55:00', 114.352100, 30.511200),
  (5407, 5007, 3019, 'BEFORE', '/files/demo/5007-before.jpg', 'WO20261123001 2026-11-24 14:10 武汉市东湖高新区关山大道 355 号 6 栋 903', '2026-11-24 14:10:00', 114.419200, 30.473100);

INSERT INTO `order_signature` (`id`, `order_id`, `customer_name`, `image_url`, `sign_ip`, `device_id`, `user_agent`, `signed_at`) VALUES
  (5501, 5008, '郑先生', '/files/demo/5008-sign.png', '117.136.12.33', 'demo-device-02', 'DispatchApp/1.0 (Android 14)', '2026-11-21 11:12:00'),
  (5502, 5009, '冯女士', '/files/demo/5009-sign.png', '117.136.55.18', 'demo-device-03', 'DispatchApp/1.0 (Android 13)', '2026-11-19 09:58:00'),
  (5503, 5010, '许先生', '/files/demo/5010-sign.png', '117.136.77.42', 'demo-device-04', 'DispatchApp/1.0 (Android 14)', '2026-11-16 16:05:00');

-- 收费
INSERT INTO `order_charge` (`id`, `order_id`, `technician_id`, `door_fee`, `material_fee`, `total_fee`, `pay_method`, `pay_status`, `pay_no`, `pay_channel`, `paid_at`, `remark`) VALUES
  (5601, 5008, 3003, 50.00, 128.00, 178.00, 'SCAN', 'PAID', 'PAY20261121110001', 'MOCK', '2026-11-21 11:18:00', 'RO 膜1个'),
  (5602, 5009, 3011, 60.00, 28.00, 88.00, 'CASH', 'PAID', NULL, 'CASH', '2026-11-19 09:59:00', '客户现金支付'),
  (5603, 5010, 3001, 50.00, 45.00, 95.00, 'CASH', 'PAID', NULL, 'CASH', '2026-11-16 16:02:00', '滤芯 1 个');

-- 回访
INSERT INTO `revisit` (`id`, `order_id`, `technician_id`, `plan_date`, `status`, `score`, `content`, `handler_id`, `handled_at`) VALUES
  (5701, 5008, 3003, '2026-11-22', 'PENDING', NULL, NULL, NULL, NULL),
  (5702, 5009, 3011, '2026-11-20', 'PENDING', NULL, NULL, NULL, NULL),
  (5703, 5010, 3001, '2026-11-17', 'DONE', 5, '客户反馈安装规范、讲解清楚，无问题', 1002, '2026-11-17 10:30:00');

-- 投诉示例（关联工单，可追溯）
INSERT INTO `complaint` (`id`, `complaint_no`, `order_id`, `technician_id`, `customer_name`, `customer_phone`, `type`, `content`, `status`, `handle_result`, `handler_id`, `handled_at`, `source`) VALUES
  (5801, 'TS20261124001', 5007, 3019, '吴女士', '13711110007', '时效', '约定下午两点到，师傅到得晚，且未提前电话告知', 'PROCESSING', NULL, 1002, NULL, 'MANUAL');

INSERT INTO `complaint_log` (`id`, `complaint_id`, `from_status`, `to_status`, `content`, `operator_id`, `operator_name`, `created_at`) VALUES
  (58011, 5801, NULL, 'PENDING', '人工登记投诉：约定下午两点到，师傅到得晚，且未提前电话告知', 1002, '张客服', '2026-11-24 15:10:00'),
  (58012, 5801, 'PENDING', 'PROCESSING', '客服已受理，开始核实处理', 1002, '张客服', '2026-11-24 15:25:00');

-- ---------------- 提成规则 ----------------
INSERT INTO `commission_rule` (`id`, `rule_name`, `scope`, `scope_value`, `calc_mode`, `project_type`, `amount_mode`, `rate`, `fixed_amount`, `effective_from`, `effective_to`, `priority`, `enabled`) VALUES
  (6001, '默认按单提成 20%',   'ALL', NULL, 'PER_ORDER', NULL,       'RATE',  0.2000, 0.00, '2026-01-01', NULL, 0, 1),
  (6002, '净水器安装 30%',     'ALL', NULL, 'PER_ITEM',  '净水器安装', 'RATE',  0.3000, 0.00, '2026-01-01', NULL, 10, 1),
  (6003, '净水器维修 28%',     'ALL', NULL, 'PER_ITEM',  '净水器维修', 'RATE',  0.2800, 0.00, '2026-01-01', NULL, 10, 1),
  (6004, '家电维修 25%',       'ALL', NULL, 'PER_ITEM',  '家电维修',   'RATE',  0.2500, 0.00, '2026-01-01', NULL, 5,  1);

-- ---------------- 系统配置 ----------------
INSERT INTO `sys_config` (`id`, `config_key`, `config_value`, `remark`) VALUES
  (7001, 'checkin.max_deviation_m', '500',  '打卡允许偏差（米），超过即判异常'),
  (7002, 'checkin.max_accuracy_m',  '100',  '定位精度上限（米），超过即判异常'),
  (7003, 'checkin.allow_mock',      'false','是否允许模拟定位打卡'),
  (7004, 'dispatch.weight.region',  '30',   '派工权重：区域（%）'),
  (7005, 'dispatch.weight.skill',   '25',   '派工权重：技能（%）'),
  (7006, 'dispatch.weight.load',    '20',   '派工权重：负载（%）'),
  (7007, 'dispatch.weight.score',   '15',   '派工权重：评分（%）'),
  (7008, 'dispatch.weight.distance','10',   '派工权重：距离（%）'),
  (7009, 'dispatch.recommend_size','3',     '推荐候选人数'),
  (7010, 'revisit.delay_days',      '1',    '完工后 T+N 天生成回访任务'),
  (7011, 'photo.required_types',    'BEFORE,AFTER', '完工必须的过程照片类型'),
  (7012, 'settlement.min_amount',   '0',    '结算单最低金额（元），低于则跳过'),
  (7013, 'settlement.material_in_base', 'true', '计费基数是否含材料费：true 按工单合计，false 只按上门费');

-- ---------------- 配件三单演示数据 ----------------
-- 库存等式：期初 + 领用出库 + 退库入库 = 当前库存（核销不改变仓库总量，只做成本归集）
UPDATE `part` SET `stock` = 59  WHERE `id` = 4003;  -- 60 - 1（领用）
UPDATE `part` SET `stock` = 59  WHERE `id` = 4012;  -- 60 - 2 + 1
UPDATE `part` SET `stock` = 300 WHERE `id` = 4015;  -- 300 - 2 + 2
UPDATE `part` SET `stock` = 118 WHERE `id` = 4001;  -- 120 - 2（领用）

INSERT INTO `part_document`
  (`id`, `doc_no`, `doc_type`, `technician_id`, `order_id`, `total_amount`, `status`, `remark`,
   `audit_by`, `audit_at`, `audit_remark`, `created_at`) VALUES
  (4401, 'LY-20261121-001', 'PICK',      3003, NULL, 128.00, 'APPROVED', '更换 RO 膜备料',        1002, '2026-11-21 09:45:00', '同意，仓库已出库', '2026-11-21 09:40:00'),
  (4402, 'HX-20261121-001', 'WRITE_OFF', 3003, 5008, 128.00, 'APPROVED', '工单已换 RO 膜',        1002, '2026-11-21 11:10:00', '与照片一致',       '2026-11-21 11:08:00'),
  (4403, 'LY-20261119-001', 'PICK',      3011, NULL,  62.00, 'APPROVED', '洗衣机安装备料',        1004, '2026-11-19 08:50:00', '同意',             '2026-11-19 08:46:00'),
  (4404, 'HX-20261119-001', 'WRITE_OFF', 3011, 5009,  28.00, 'APPROVED', '进水管 1 根用于该单',   1004, '2026-11-19 09:52:00', '已核',             '2026-11-19 09:50:00'),
  (4405, 'TK-20261119-001', 'RETURN',    3011, NULL,  34.00, 'APPROVED', '剩余物料退回仓库',      1004, '2026-11-19 10:22:00', '清点无误',         '2026-11-19 10:20:00'),
  (4406, 'LY-20261122-001', 'PICK',      3019, NULL,  50.00, 'APPROVED', '关山大道工单备 PP 棉',  1002, '2026-11-22 16:40:00', '同意',             '2026-11-22 16:36:00'),
  (4407, 'HX-20261124-001', 'WRITE_OFF', 3019, 5007,  25.00, 'PENDING',  '换前置 PP 棉 1 个',     NULL, NULL,                  NULL,               '2026-11-24 14:20:00'),
  (4408, 'LY-20261125-001', 'PICK',      3014, NULL, 180.00, 'PENDING',  '热水器安装用增压泵',    NULL, NULL,                  NULL,               '2026-11-25 09:05:00');

INSERT INTO `part_document_item`
  (`id`, `document_id`, `part_id`, `part_name`, `qty`, `price`, `amount`, `created_at`) VALUES
  (4501, 4401, 4003, 'RO 反渗透膜 75G',    1, 128.00, 128.00, '2026-11-21 09:40:00'),
  (4502, 4402, 4003, 'RO 反渗透膜 75G',    1, 128.00, 128.00, '2026-11-21 11:08:00'),
  (4503, 4403, 4012, '洗衣机进水管 1.5m',  2,  28.00,  56.00, '2026-11-19 08:46:00'),
  (4504, 4403, 4015, '生料带',             2,   3.00,   6.00, '2026-11-19 08:46:00'),
  (4505, 4404, 4012, '洗衣机进水管 1.5m',  1,  28.00,  28.00, '2026-11-19 09:50:00'),
  (4506, 4405, 4012, '洗衣机进水管 1.5m',  1,  28.00,  28.00, '2026-11-19 10:20:00'),
  (4507, 4405, 4015, '生料带',             2,   3.00,   6.00, '2026-11-19 10:20:00'),
  (4508, 4406, 4001, 'PP 棉滤芯 10寸',     2,  25.00,  50.00, '2026-11-22 16:36:00'),
  (4509, 4407, 4001, 'PP 棉滤芯 10寸',     1,  25.00,  25.00, '2026-11-24 14:20:00'),
  (4510, 4408, 4011, '净水器增压泵',       1, 180.00, 180.00, '2026-11-25 09:05:00');

INSERT INTO `part_stock_log`
  (`id`, `part_id`, `change_type`, `change_qty`, `before_qty`, `after_qty`, `biz_id`, `order_id`, `operator_id`, `remark`, `created_at`) VALUES
  (4201, 4003, 'PICK',      -1,  60,  59, 4401, NULL, 1002, '领用单 LY-20261121-001', '2026-11-21 09:45:00'),
  (4202, 4003, 'WRITE_OFF',  0,  59,  59, 4402, 5008, 1002, '核销单 HX-20261121-001', '2026-11-21 11:10:00'),
  (4203, 4012, 'PICK',      -2,  60,  58, 4403, NULL, 1004, '领用单 LY-20261119-001', '2026-11-19 08:50:00'),
  (4204, 4015, 'PICK',      -2, 300, 298, 4403, NULL, 1004, '领用单 LY-20261119-001', '2026-11-19 08:50:00'),
  (4205, 4012, 'WRITE_OFF',  0,  58,  58, 4404, 5009, 1004, '核销单 HX-20261119-001', '2026-11-19 09:52:00'),
  (4206, 4012, 'RETURN',     1,  58,  59, 4405, NULL, 1004, '退库单 TK-20261119-001', '2026-11-19 10:22:00'),
  (4207, 4015, 'RETURN',     2, 298, 300, 4405, NULL, 1004, '退库单 TK-20261119-001', '2026-11-19 10:22:00'),
  (4208, 4001, 'PICK',      -2, 120, 118, 4406, NULL, 1002, '领用单 LY-20261122-001', '2026-11-22 16:40:00');
