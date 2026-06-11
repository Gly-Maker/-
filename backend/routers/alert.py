import secrets
from datetime import datetime, timedelta
from fastapi import APIRouter
from models import AlertRequest, AlertToken
from services.email_service import send_email
from routers.family import get_contacts

router = APIRouter(prefix="/api/v1/alert", tags=["alert"])

# 内存存储
_alert_tokens: dict[str, AlertToken] = {}


@router.post("/send")
async def send_alert(req: AlertRequest):
    """
    向用户所有绑定的家属发送邮件告警。
    每封邮件包含一个唯一链接，24小时有效。
    """
    contacts = get_contacts(req.user_id)
    if not contacts:
        return {"success": False, "message": "该用户未绑定家属", "sent": 0}

    token = secrets.token_urlsafe(32)
    _alert_tokens[token] = AlertToken(
        token=token,
        user_id=req.user_id,
        alert_title=req.alert_title,
        value=req.value,
        recorded_at=req.recorded_at,
        expires_at=datetime.now() + timedelta(hours=24),
    )

    link = f"http://192.168.0.106:8000/alert/{token}"

    sent = 0
    for c in contacts:
        html = _build_email_html(c.name, req.user_name, req.alert_title, req.value, req.recorded_at, link)
        ok = await send_email(c.email, f"【健康管家】{req.user_name}{req.alert_title}", html)
        if ok:
            sent += 1

    return {"success": sent > 0, "message": f"已向{sent}位家属发送邮件", "sent": sent}


def _build_email_html(family_name: str, user_name: str, alert_title: str, value: str, recorded_at: str, link: str) -> str:
    return f"""<!DOCTYPE html>
<html lang="zh-CN">
<head><meta charset="UTF-8"></head>
<body style="font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif; background: #f5f7fa; padding: 20px;">
  <div style="max-width: 480px; margin: 0 auto; background: #fff; border-radius: 16px; padding: 28px; box-shadow: 0 2px 8px rgba(0,0,0,0.06);">
    <p style="font-size: 16px; color: #333;">{family_name}，您好：</p>
    <p style="font-size: 16px; color: #333; line-height: 1.8;">
      <strong>{user_name}</strong> 的健康数据出现异常，请注意关注：
    </p>
    <div style="background: #fff3e0; border-radius: 10px; padding: 16px; margin: 16px 0;">
      <p style="font-size: 28px; font-weight: bold; color: #e65100; margin: 0 0 8px 0;">{alert_title}</p>
      <p style="font-size: 20px; color: #333; margin: 0;">测量值：<strong>{value}</strong></p>
      <p style="font-size: 14px; color: #999; margin: 8px 0 0 0;">记录时间：{recorded_at}</p>
    </div>
    <a href="{link}" style="display: block; text-align: center; background: #1976d2; color: #fff; text-decoration: none; padding: 14px; border-radius: 10px; font-size: 18px; font-weight: bold;">查看详情</a>
    <p style="font-size: 12px; color: #bbb; text-align: center; margin-top: 16px;">此链接24小时内有效 · 健康管家</p>
  </div>
</body>
</html>"""