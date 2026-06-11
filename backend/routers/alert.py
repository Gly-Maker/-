import secrets
from datetime import datetime, timedelta
from fastapi import APIRouter, Request
from fastapi.responses import HTMLResponse
from fastapi.templating import Jinja2Templates
from models import SmsAlertRequest, AlertToken
from services.sms_service import send_sms
from routers.family import get_contacts

router = APIRouter(prefix="/api/v1/alert", tags=["alert"])
templates = Jinja2Templates(directory="templates")

# 内存存储（生产环境应改为 Redis）
_alert_tokens: dict[str, AlertToken] = {}


@router.post("/send-sms")
async def send_sms_alert(req: SmsAlertRequest):
    """
    向用户所有绑定的家属发送短信告警。
    每条短信包含一个唯一链接，24小时有效。
    """
    contacts = get_contacts(req.user_id)
    if not contacts:
        return {"success": False, "message": "该用户未绑定家属", "sent": 0}

    token = secrets.token_urlsafe(32)
    _alert_tokens[token] = AlertToken(
        token=token,
        user_id=req.user_id,
        alert_type=req.alert_type,
        alert_title=req.alert_title,
        value=req.value,
        recorded_at=req.recorded_at,
        expires_at=datetime.now() + timedelta(hours=24),
    )

    # 构造短信内容
    link = f"http://10.0.2.2:8000/alert/{token}"
    msg = f"【健康管家】{req.user_name}{req.alert_title}（{req.value}），点击查看详情：{link}"

    sent = 0
    for c in contacts:
        ok = await send_sms(c.phone, msg)
        if ok:
            sent += 1

    return {"success": sent > 0, "message": f"已向{sent}位家属发送短信", "sent": sent}