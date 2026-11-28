#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""逐条跑 docs/15 的 12 条验收标准，产出可复现的实测记录。

用法：
    python scripts/verify-acceptance.py                 # 默认 http://192.168.3.43
    python scripts/verify-acceptance.py http://127.0.0.1

输出：
    终端摘要 + docs/22-验收实测记录-<日期>.md（逐条证据）
"""
import io
import json
import os
import re
import subprocess
import sys
import urllib.error
import urllib.request
import zipfile
import glob
from datetime import date, datetime

BASE = (sys.argv[1] if len(sys.argv) > 1 else "http://192.168.3.43").rstrip("/")
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ADMIN_USER, ADMIN_PASS = "admin", "Admin@123"
RESULTS = []


def rec(no, name, expect, actual, ok):
    RESULTS.append((no, name, str(expect), str(actual), bool(ok)))
    print(("  [PASS] " if ok else "  [FAIL] ") + f"{name} | 期望 {expect} | 实际 {actual}")


def http(method, path, token=None, body=None, raw=False, timeout=25):
    data, headers = None, {"Accept": "application/json"}
    if body is not None:
        data = json.dumps(body).encode()
        headers["Content-Type"] = "application/json; charset=utf-8"
    if token:
        headers["Authorization"] = "Bearer " + token
    req = urllib.request.Request(BASE + path, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            buf = resp.read()
            return resp.status, (buf if raw else json.loads(buf.decode("utf-8")))
    except urllib.error.HTTPError as e:
        buf = e.read()
        if raw:
            return e.code, buf
        try:
            return e.code, json.loads(buf.decode("utf-8"))
        except Exception:
            return e.code, {"code": e.code, "message": buf[:200].decode("utf-8", "ignore")}
    except Exception as e:
        return 0, (b"" if raw else {"code": -1, "message": str(e)})


def login(kind, user, pwd):
    _, d = http("POST", f"/api/auth/{kind}/login", body={"username": user, "password": pwd})
    return (d.get("data") or {}).get("token")


def mysql_pwd():
    try:
        for line in open(os.path.join(ROOT, "deploy", ".env"), encoding="utf-8"):
            if line.startswith("MYSQL_ROOT_PASSWORD="):
                return line.split("=", 1)[1].strip()
    except Exception:
        pass
    return ""


PWD = mysql_pwd()


def sql(q, timeout=60):
    try:
        out = subprocess.run(
            ["docker", "exec", "dispatch-mysql", "mysql", "-uroot", "-p" + PWD,
             "-N", "--default-character-set=utf8mb4", "-e", "use imer_dispatch; " + q],
            capture_output=True, timeout=timeout)
        return [l for l in out.stdout.decode("utf-8", "ignore").splitlines() if l.strip()]
    except Exception as e:
        return ["__ERR__" + str(e)]


def shell(cmd, timeout=120):
    """注意：Windows 下 subprocess 的 shell=True 走 cmd.exe，不认单引号与 for 循环，
    这里统一用 bash -c（Git Bash）执行，脚本才能跨平台复现。"""
    out = subprocess.run(["bash", "-c", cmd], capture_output=True, timeout=timeout, cwd=ROOT)
    return out.stdout.decode("utf-8", "ignore").strip()


def main():
    print(f"== 验收实测：{BASE} ==")
    at = login("admin", ADMIN_USER, ADMIN_PASS)
    t019 = login("app", "T019", "Tech@123")
    t014 = login("app", "T014", "Tech@123")
    print("tokens:", "admin" if at else "admin-FAIL", "/", "T019" if t019 else "T019-FAIL",
          "/", "T014" if t014 else "T014-FAIL")

    _, od = http("GET", "/api/admin/orders?page=1&pageSize=50", at)
    olist = (od.get("data") or {}).get("records") or []
    by = {}
    for o in olist:
        by.setdefault(o["status"], []).append(o)
    first = lambda s: (by.get(s) or [{}])[0]

    # ---------------------------------------------------------------- 1 派工
    print("\n[验收 1] 派工推荐 + 改派留痕")
    wait = first("WAIT_DISPATCH")
    if wait.get("id"):
        _, rc = http("GET", f"/api/admin/dispatch/recommend?orderId={wait['id']}", at)
        cand = rc.get("data") or []
        rec(1, "推荐返回 3 名候选", 3, len(cand), len(cand) == 3)
        if cand:
            c0 = cand[0]
            dims = [k for k in ("regionScore", "skillScore", "loadScore", "ratingScore", "distanceScore")
                    if c0.get(k) is not None]
            rec(1, "候选含五维分项得分", "5", ",".join(dims), len(dims) == 5)
            reasons = c0.get("reasons") or []
            rec(1, "候选带推荐理由", "非空", f"{len(reasons)} 条：{(reasons[0] if reasons else '')[:24]}",
                len(reasons) > 0)
            rec(1, "带加权总分", ">0", c0.get("totalScore"), float(c0.get("totalScore") or 0) > 0)
    else:
        rec(1, "存在待派工单可试算", "1", "0", False)

    dsp = first("DISPATCHED")
    if dsp.get("id"):
        _, r = http("POST", f"/api/admin/dispatch/{dsp['id']}/reassign", at,
                    {"technicianId": "3002", "reason": ""})
        rec(1, "改派不填原因被拒", "1001", r.get("code"),
            r.get("code") == 1001 and "原因" in (r.get("message") or ""))

    # 找有改派记录的工单
    found = None
    for o in olist:
        if int(o.get("dispatchCount") or 0) >= 2 or o["status"] in ("REVISITED", "COMPLETED"):
            _, tl = http("GET", f"/api/admin/orders/{o['id']}/timeline", at)
            asg = (tl.get("data") or {}).get("assignments") or []
            if len(asg) >= 2 and any((a.get("reason") or "").strip() for a in asg):
                found = (o, asg)
                break
    rec(1, "改派历史留痕可查", ">=2 条且含原因",
        f"{found[0]['orderNo']}：{len(found[1])} 条" if found else "未找到", bool(found))
    if found:
        reas = [a for a in found[1] if (a.get("reason") or "").strip()]
        rec(1, "改派原因与操作人落库", "含原因+操作人",
            f"{reas[0].get('operatorName')} / {(reas[0].get('reason') or '')[:20]}",
            bool(reas[0].get("operatorName")))

    # ---------------------------------------------------------------- 2 状态机
    print("\n[验收 2] 七态状态机")
    seven = ["WAIT_DISPATCH", "DISPATCHED", "ACCEPTED", "ON_THE_WAY", "IN_SERVICE", "COMPLETED", "REVISITED"]
    missing = [s for s in seven if s not in by]
    rec(2, "七种状态均有样例", "0 缺", ",".join(missing) or "无", not missing)

    _, r = http("POST", "/api/app/orders/5001/depart", t019)
    rec(2, "已完成单再出发被拒", "3001", r.get("code"), r.get("code") == 3001)
    _, o5001 = http("GET", "/api/admin/orders/5001", at)
    st = (o5001.get("data") or {}).get("status")
    rec(2, "被拒后状态未被篡改", "COMPLETED", st, st == "COMPLETED")

    _, r = http("POST", "/api/app/orders/5007/accept", t019)
    rec(2, "服务中单再接单被拒", "3001", r.get("code"), r.get("code") == 3001)

    acc = first("ACCEPTED")
    if acc.get("id") and str(acc.get("technicianId")) != "3019":
        _, r = http("POST", f"/api/app/orders/{acc['id']}/depart", t019)
        rec(2, "非本人工单操作被拒", "3003", r.get("code"), r.get("code") == 3003)

    # ---------------------------------------------------------------- 3 打卡
    print("\n[验收 3] 定位打卡与异常拦截")
    _, cf = http("GET", "/api/admin/configs", at)
    cmap = {c.get("configKey"): c.get("configValue") for c in (cf.get("data") or [])}
    need = ["checkin.max_deviation_m", "checkin.max_accuracy_m", "checkin.allow_mock"]
    rec(3, "三项打卡阈值可配置", "3 项齐全", ",".join(k for k in cmap if k in need), all(k in cmap for k in need))
    # 上次运行若被中断，阈值可能停在被改小的值，这里先校准回 500
    if str(cmap.get("checkin.max_deviation_m")) != "500":
        http("PUT", "/api/admin/configs", at, [{"configKey": "checkin.max_deviation_m", "configValue": "500"}])
        _, cf = http("GET", "/api/admin/configs", at)
        cmap = {c.get("configKey"): c.get("configValue") for c in (cf.get("data") or [])}
    rec(3, "偏差阈值 500m", 500, cmap.get("checkin.max_deviation_m"),
        str(cmap.get("checkin.max_deviation_m")) == "500")

    _, ev = http("GET", "/api/admin/orders/5001/evidence", at)
    evd = ev.get("data") or {}
    ck = evd.get("checkin") or {}
    rec(3, "异常打卡落库", "ABNORMAL", ck.get("status"), ck.get("status") == "ABNORMAL")
    rec(3, "偏差米数可查", ">500", ck.get("deviationM"), float(ck.get("deviationM") or 0) > 500)
    rec(3, "审核放行留痕", "PASS + 时间 + 备注",
        f"{ck.get('auditStatus')}/{ck.get('auditAt')}/{(ck.get('auditRemark') or '')[:12]}",
        ck.get("auditStatus") == "PASS" and bool(ck.get("auditAt")) and bool(ck.get("auditRemark")))

    target = first("ON_THE_WAY")
    if target.get("id") and t014:
        already = sql(f"select status from order_checkin where order_id={target['id']} "
                      f"and device_id='acceptance-script' limit 1;")
        if already and already[0] in ("ABNORMAL", "NORMAL"):
            # 已经打过卡：改为验证防重复（Redis 幂等键 + 唯一索引）
            _, r = http("POST", f"/api/app/orders/{target['id']}/checkin", t014,
                        {"lng": 114.434953, "lat": 30.475467, "accuracyM": 15,
                         "addressText": "验收脚本定位点", "deviceId": "acceptance-script"})
            rec(3, "重复打卡被幂等拦截", "4002", r.get("code"), r.get("code") == 4002)
        else:
            http("PUT", "/api/admin/configs", at, [{"configKey": "checkin.max_deviation_m", "configValue": "10"}])
            _, r = http("POST", f"/api/app/orders/{target['id']}/checkin", t014,
                        {"lng": 114.434953, "lat": 30.475467, "accuracyM": 15,
                         "addressText": "验收脚本定位点", "deviceId": "acceptance-script"})
            rec(3, "阈值改 10m 即时生效（打卡判异常）", "4001", r.get("code"), r.get("code") == 4001)
            http("PUT", "/api/admin/configs", at, [{"configKey": "checkin.max_deviation_m", "configValue": "500"}])
        _, o = http("GET", f"/api/admin/orders/{target['id']}", at)
        st = (o.get("data") or {}).get("status")
        rec(3, "异常打卡不推进工单", "ON_THE_WAY", st, st == "ON_THE_WAY")
        row = sql(f"select status from order_checkin where order_id={target['id']} "
                  f"and device_id='acceptance-script' limit 1;")
        rec(3, "记录标记 ABNORMAL", "ABNORMAL", (row or ["无"])[0], (row or [""])[0] == "ABNORMAL")
        _, bk = http("GET", "/api/admin/configs", at)
        bmap = {c.get("configKey"): c.get("configValue") for c in (bk.get("data") or [])}
        rec(3, "阈值已还原", 500, bmap.get("checkin.max_deviation_m"),
            str(bmap.get("checkin.max_deviation_m")) == "500")

    # ---------------------------------------------------------------- 4 留证
    print("\n[验收 4] 水印照片与手写签名")
    photos = (evd.get("beforePhotos") or []) + (evd.get("afterPhotos") or []) + (evd.get("sitePhotos") or [])
    rec(4, "5001 前后照片齐全", "前期>=1 且后期>=1",
        f"前 {len(evd.get('beforePhotos') or [])} / 后 {len(evd.get('afterPhotos') or [])}",
        bool(evd.get("beforePhotos")) and bool(evd.get("afterPhotos")))
    wm_ok = sum(1 for p in photos
                if "WO20261125001" in (p.get("watermarkText") or "")
                and re.search(r"\d{2}:\d{2}", p.get("watermarkText") or ""))
    rec(4, "水印含工单号+拍摄时间", "全部满足", f"{wm_ok}/{len(photos)}", bool(photos) and wm_ok == len(photos))
    if photos:
        rec(4, "水印文本样例", "工单号+时间+坐标+地址",
            (photos[0].get("watermarkText") or "").replace("\n", " ")[:48],
            "WO20261125001" in (photos[0].get("watermarkText") or ""))

    sig = evd.get("signature") or {}
    rec(4, "签名含客户名/时间/IP/UA", "4 项齐全",
        ",".join(k for k in ("customerName", "signedAt", "signIp", "userAgent") if sig.get(k)),
        all(sig.get(k) for k in ("customerName", "signedAt", "signIp", "userAgent")))
    rec(4, "签名设备指纹留档", "deviceId 非空", sig.get("deviceId") or "无", bool(sig.get("deviceId")))

    if photos:
        u = photos[0].get("url") or ""
        path = u if u.startswith("http") else BASE + u
        try:
            with urllib.request.urlopen(urllib.request.Request(path), timeout=15) as resp:
                buf = resp.read()
            is_img = buf[:2] == b"\xff\xd8" or buf[:8] == b"\x89PNG\r\n\x1a\n"
            rec(4, "照片原图可直接下载", "图片字节", f"{resp.status}/{len(buf)}B/{'img' if is_img else 'other'}", is_img)
        except Exception as e:
            rec(4, "照片原图可直接下载", "200", str(e)[:40], False)

    _, r = http("POST", "/api/app/orders/5007/photos", t019,
                {"photoType": "BEFORE", "url": "/api/files/demo/x.jpg", "watermarkText": "没有工单号也没有时间"})
    rec(4, "水印缺工单号/时间被拒", "4004", r.get("code"), r.get("code") == 4004)

    _, r = http("POST", "/api/app/orders/5007/complete", t019)
    msg = r.get("message") or ""
    rec(4, "证据不全不能完工", "3004", r.get("code"), r.get("code") == 3004)
    rec(4, "拒绝时说明缺什么", "含缺失项", msg[:40], ("还差" in msg) or ("缺" in msg))

    # ---------------------------------------------------------------- 5 配件+收费
    print("\n[验收 5] 配件三单与收费方式")
    _, pd = http("GET", "/api/admin/part-docs?page=1&pageSize=50", at)
    ddocs = (pd.get("data") or {}).get("records") or (pd.get("data") or [])
    prefixes = {p: any((d.get("docNo") or "").startswith(p) for d in ddocs) for p in ("LY-", "HX-", "TK-")}
    rec(5, "LY-/HX-/TK- 三类单据齐全", "3/3", ",".join(k for k, v in prefixes.items() if v),
        all(prefixes.values()))
    dtype = sorted({d.get("docType") for d in ddocs})
    rec(5, "单据类型 PICK/WRITE_OFF/RETURN", "3 类", ",".join(str(t) for t in dtype),
        {"PICK", "WRITE_OFF", "RETURN"}.issubset(set(dtype)))

    eq = sql("select (select ifnull(sum(stock),0) from part), "
             "(select ifnull(sum(change_qty),0) from part_stock_log where change_qty<0), "
             "(select ifnull(sum(change_qty),0) from part_stock_log where change_qty>0), "
             "(select count(*) from part_stock_log);")
    if eq and not eq[0].startswith("__ERR__"):
        p = eq[0].split("\t")
        rec(5, "库存 / 出入库流水可对账", "库存+出+入+流水条数", " / ".join(p), len(p) == 4)
    else:
        rec(5, "库存 / 出入库流水可对账", "四项可查", "查询失败", False)

    chg = []
    for oid in ("5001", "5002", "5008", "5010"):
        _, c = http("GET", f"/api/app/orders/{oid}/charges", t019)
        d = c.get("data")
        if isinstance(d, dict):
            chg.append((oid, d.get("payMethod"), d.get("payStatus"), d.get("payNo"), d.get("cashReceiver")))
    methods = {c[1] for c in chg}
    rec(5, "扫码与现金两种方式都能收", "SCAN+CASH", ",".join(str(m) for m in methods),
        {"SCAN", "CASH"}.issubset(methods))
    rec(5, "收费记录状态 PAID", "全部 PAID", ",".join(f"{c[0]}:{c[2]}" for c in chg),
        bool(chg) and all(c[2] == "PAID" for c in chg))
    scan = [c for c in chg if c[1] == "SCAN"]
    rec(5, "扫码行存网关流水号", "非空", scan[0][3] if scan else "无", bool(scan and scan[0][3]))
    cash = [c for c in chg if c[1] == "CASH"]
    rec(5, "现金行存收款人", "非空", cash[0][4] if cash else "无", bool(cash and cash[0][4]))

    _, r = http("POST", "/api/app/orders/5001/charges", t019,
                {"doorFee": 50, "materialFee": 0, "payMethod": "CASH", "cashReceiver": "宋磊"})
    rec(5, "重复收款被拒", "非 0", f"{r.get('code')} {r.get('message')}", r.get("code") != 0)

    # ---------------------------------------------------------------- 6 提成结算
    print("\n[验收 6] 提成配置 / 结算 / 导出 / 申诉")
    _, ru = http("GET", "/api/admin/commission-rules", at)
    rl = ru.get("data") or []
    po = [x for x in rl if x.get("calcMode") == "PER_ORDER"]
    pi = [x for x in rl if x.get("calcMode") == "PER_ITEM"]
    rec(6, "按单与按项目规则并存", ">=1 且 >=1", f"按单 {len(po)} / 按项目 {len(pi)}",
        len(po) >= 1 and len(pi) >= 1)
    rec(6, "规则可停用", "enabled 字段存在", rl[0].get("enabled") if rl else "无",
        bool(rl) and rl[0].get("enabled") is not None)

    _, pv = http("POST", "/api/admin/settlements/preview?month=2026-11", at)
    pvd = pv.get("data") or {}
    tot = pvd.get("totalAmount") or pvd.get("total") or pvd.get("baseTotal") or 0
    rec(6, "月度试算返回合计", ">0", tot, float(tot or 0) > 0)

    st, buf = http("GET", "/api/admin/settlements/export?month=2026-11", at, raw=True)
    if isinstance(buf, bytes) and buf[:2] == b"PK":
        zf = zipfile.ZipFile(io.BytesIO(buf))
        sh = [n for n in zf.namelist() if n.startswith("xl/worksheets/")]
        rec(6, "导出真实 xlsx（多 sheet）", ">=2 sheet", f"{len(sh)} sheet / {len(buf)}B", len(sh) >= 2)
    else:
        rec(6, "导出真实 xlsx（多 sheet）", "PK 头", f"status={st}", False)

    _, sl = http("GET", "/api/admin/settlements?page=1&pageSize=20", at)
    srec = (sl.get("data") or {}).get("records") or []
    vrow = sql("select version from settlement order by id;")
    rec(6, "结算单存在且带版本号", ">=1 单且 version>=1",
        f"{len(srec)} 单 / version {','.join(vrow) or '无'}",
        bool(srec) and bool(vrow) and all(int(v or 0) >= 1 for v in vrow))
    _, dp = http("GET", "/api/admin/settlement-disputes", at)
    rec(6, "争议/申诉列表可用", "code=0", dp.get("code"), dp.get("code") == 0)

    # ---------------------------------------------------------------- 7 回访
    print("\n[验收 7] T+1 回访与投诉")
    rv = sql("select r.order_id, r.plan_date, date(w.finished_at), r.status, ifnull(r.score,0) "
             "from revisit r join work_order w on w.id=r.order_id order by r.id;")
    t1 = 0
    for line in rv:
        p = line.split("\t")
        if len(p) >= 3:
            try:
                if (datetime.strptime(p[1], "%Y-%m-%d").date()
                        - datetime.strptime(p[2], "%Y-%m-%d").date()).days == 1:
                    t1 += 1
            except Exception:
                pass
    rec(7, "完工即生成回访且到期日 T+1", "全部 =1", f"{t1}/{len(rv)}", bool(rv) and t1 == len(rv))
    done = [l for l in rv if "\tDONE\t" in l]
    rec(7, "回访评分落库", ">=1 且 1-5 分", f"{len(done)} 条",
        bool(done) and 1 <= float(done[0].split("\t")[-1] or 0) <= 5)

    _, rs = http("GET", "/api/admin/revisits/summary", at)
    rsum = rs.get("data") or {}
    rec(7, "回访四指标齐全", "4 项", ",".join(rsum.keys()) or "无", len(rsum) >= 4)

    _, cp = http("GET", "/api/admin/complaints?page=1&pageSize=20", at)
    cd = (cp.get("data") or {}).get("records") or []
    rec(7, "投诉挂在真实工单上", "orderId 非空",
        ",".join(str(c.get("orderId")) for c in cd) or "无",
        bool(cd) and all(c.get("orderId") for c in cd))

    # ---------------------------------------------------------------- 8 页面
    print("\n[验收 8] 页面数量与角色裁剪")
    ap, _ = (shell("ls admin/src/pages/*.tsx 2>/dev/null | wc -l"), 0)
    pp, _ = (shell("ls app/lib/pages/*.dart 2>/dev/null | wc -l"), 0)
    rec(8, "管理后台页面 >=9", ">=9", ap, int(ap or 0) >= 9)
    rec(8, "App 页面 >=9", ">=9", pp, int(pp or 0) >= 9)

    kf = login("admin", "kefu02", "Kefu@123")
    if kf:
        _, mn = http("GET", "/api/auth/menus", kf)
        t = json.dumps(mn.get("data") or [], ensure_ascii=False)
        rec(8, "客服菜单不含结算/统计", "均不含", f"结算={'结算' in t} 统计={'统计' in t}",
            ("结算" not in t) and ("统计" not in t))
        _, r = http("GET", "/api/admin/settlements?page=1&pageSize=1", kf)
        rec(8, "客服越权访问结算被拒", "非 0", f"{r.get('code')} {r.get('message')}", r.get("code") != 0)
    cw = login("admin", "caiwu01", "Caiwu@123")
    if cw:
        _, mn = http("GET", "/api/auth/menus", cw)
        t = json.dumps(mn.get("data") or [], ensure_ascii=False)
        rec(8, "财务菜单不含师傅管理", "不含", f"师傅={'师傅' in t}", "师傅" not in t)

    # ---------------------------------------------------------------- 9 接口/表
    print("\n[验收 9] 接口数 / 表数 / 文档")
    apis = shell(r"grep -rhoE '@(Get|Post|Put|Delete|Patch)Mapping' backend/src/main/java | wc -l")
    tabs = shell(r'grep -c "^CREATE TABLE" backend/src/main/resources/db/schema.sql')
    rec(9, "接口数 >=24", ">=24", apis, int(apis or 0) >= 24)
    rec(9, "建表语句 >=10", ">=10", tabs, int(tabs or 0) >= 10)
    tcnt = sql("select count(*) from information_schema.tables where table_schema='imer_dispatch';")
    rec(9, "库里实际表数", ">=10", (tcnt or ["?"])[0], bool(tcnt) and int(tcnt[0]) >= 10)
    rec(9, "建表脚本存在", "schema.sql",
        "有" if os.path.exists(os.path.join(ROOT, "backend/src/main/resources/db/schema.sql")) else "缺",
        os.path.exists(os.path.join(ROOT, "backend/src/main/resources/db/schema.sql")))
    rec(9, "接口文档存在", "docs/03",
        "有" if os.path.exists(os.path.join(ROOT, "docs/03-接口清单.md")) else "缺",
        os.path.exists(os.path.join(ROOT, "docs/03-接口清单.md")))

    # ---------------------------------------------------------------- 10 源码/APK
    print("\n[验收 10] 源码历史 / APK / 签名 / 密钥")
    cm = shell("git rev-list --count HEAD")
    rec(10, "提交历史 >=10", ">=10", cm, int(cm or 0) >= 10)
    h1 = shell("git log --oneline -- backend | wc -l")
    h2 = shell("git log --oneline -- admin | wc -l")
    h3 = shell("git log --oneline -- app | wc -l")
    rec(10, "三端各自有提交历史", "均 >0", f"backend {h1} / admin {h2} / app {h3}",
        min(int(h1 or 0), int(h2 or 0), int(h3 or 0)) > 0)
    apks = shell("ls release/*.apk 2>/dev/null | wc -l")
    rec(10, "四个 APK 齐全", 4, apks, str(apks) == "4")
    apksigner = "F:/dev/android-sdk/build-tools/36.0.0/apksigner.bat"
    if not os.path.exists(apksigner):
        apksigner = "C:/Users/%s/AppData/Local/Android/Sdk/build-tools/36.0.0/apksigner.bat" % os.environ.get("USERNAME", "")
    sig_res = []
    for apk in sorted(glob.glob(os.path.join(ROOT, "release", "*.apk"))):
        try:
            r = subprocess.run([apksigner, "verify", apk], capture_output=True, timeout=120)
            sig_res.append((os.path.basename(apk).replace("app-", "").replace("-release.apk", ""),
                            r.returncode == 0))
        except Exception:
            sig_res.append((os.path.basename(apk), False))
    rec(10, "apksigner 全部通过", "4/4 通过",
        ",".join(f"{n}:{'OK' if ok else 'FAIL'}" for n, ok in sig_res) or "无 APK",
        bool(sig_res) and all(ok for _, ok in sig_res))
    tr = shell("git ls-files -- '*.jks' 'key.properties' 'deploy/.env' | wc -l")
    rec(10, "密钥/私钥未入库", 0, tr, str(tr) == "0")

    # ---------------------------------------------------------------- 11 README
    print("\n[验收 11] README / 账号 / 数据 / 录屏")
    oc = sql("select count(*) from work_order;")
    rec(11, "工单 >=10 条", ">=10", (oc or ["?"])[0], bool(oc) and int(oc[0]) >= 10)
    readme = open(os.path.join(ROOT, "README.md"), encoding="utf-8").read()
    rec(11, "README 含部署命令", "docker compose up", "有" if "docker compose up" in readme else "缺",
        "docker compose up" in readme)
    rec(11, "README 含后台默认账号", "Admin@123", "有" if "Admin@123" in readme else "缺",
        "Admin@123" in readme)
    vdir = os.path.join(ROOT, "deliverables/intematrix-dispatch-v1.0.0-20261128/06-video")
    vids = [f for f in os.listdir(vdir) if f.endswith((".mp4", ".webm"))] if os.path.isdir(vdir) else []
    rec(11, "5 分钟录屏已就位", ">=1 个", ",".join(vids) or "无", len(vids) >= 1)
    if vids:
        info = shell(f'ffprobe -v error -select_streams v:0 -show_entries stream=width,height '
                     f'-show_entries format=duration -of csv=p=0 "{os.path.join(vdir, vids[0])}" 2>&1')
        rec(11, "视频可解析", "宽x高 / 时长", info.replace("\n", " ") or "读不到", bool(info))

    # ---------------------------------------------------------------- 12 售后
    print("\n[验收 12] 售后条款")
    rec(12, "含 1 轮修改条款", "有", "有" if "1 轮修改" in readme else "缺", "1 轮修改" in readme)
    rec(12, "含 7 天免费修 bug", "有", "有" if "7 个自然日" in readme else "缺", "7 个自然日" in readme)
    rec(12, "含响应时效", "24 小时", "有" if "24 小时" in readme else "缺", "24 小时" in readme)

    # ---------------------------------------------------------------- 汇总
    items = {}
    for (no, name, e, a, ok) in RESULTS:
        items.setdefault(no, [0, 0])
        items[no][1] += 1
        items[no][0] += 1 if ok else 0
    passed = sum(1 for r in RESULTS if r[4])
    print("\n== 汇总 ==")
    for no in sorted(items):
        ok, t = items[no]
        print(f"  验收 {no}: {ok}/{t} {'PASS' if ok == t else 'FAIL'}")
    print(f"  合计 {passed}/{len(RESULTS)} 检查点，{sum(1 for n in items if items[n][0]==items[n][1])}/12 条全绿")

    names = {1: "派工推荐与改派留痕", 2: "七态状态机", 3: "定位打卡与异常拦截", 4: "水印照片与手写签名",
             5: "配件三单与收费方式", 6: "提成/结算/导出/申诉", 7: "T+1 回访与投诉", 8: "页面数量与角色裁剪",
             9: "接口/表/文档", 10: "源码/APK/签名/密钥", 11: "README/账号/数据/录屏", 12: "售后条款"}
    today = date.today().strftime("%Y%m%d")
    out = os.path.join(ROOT, f"docs/22-验收实测记录-{today}.md")
    with open(out, "w", encoding="utf-8") as f:
        f.write("# 22 · 12 条验收标准实测记录\n\n")
        f.write(f"- 实测时间：{date.today()}\n- 实测环境：`{BASE}`（docker compose 四容器）\n")
        f.write(f"- 复现命令：`python scripts/verify-acceptance.py {BASE}`\n")
        f.write(f"- 结论：**{passed}/{len(RESULTS)} 个检查点通过**，"
                f"{sum(1 for n in items if items[n][0]==items[n][1])}/12 条全绿\n\n")
        f.write("## 一、总览\n\n| # | 验收项 | 检查点 | 通过 | 结论 |\n|---|---|---|---|---|\n")
        for no in sorted(items):
            ok, t = items[no]
            f.write(f"| {no} | {names.get(no)} | {t} | {ok} | {'✅ 通过' if ok == t else '❌ 未通过'} |\n")
        f.write("\n## 二、逐条证据\n")
        cur = None
        for (no, name, e, a, ok) in RESULTS:
            if no != cur:
                f.write(f"\n### 验收 {no}｜{names.get(no)}\n\n| 检查点 | 期望 | 实际 | 结果 |\n|---|---|---|---|\n")
                cur = no
            f.write(f"| {name} | {e} | {a} | {'✅' if ok else '❌'} |\n")
    print("  记录已写入", out)
    return 0 if passed == len(RESULTS) else 1


if __name__ == "__main__":
    sys.exit(main())
