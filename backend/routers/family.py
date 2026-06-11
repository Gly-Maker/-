import uuid
from datetime import datetime
from fastapi import APIRouter, HTTPException
from models import FamilyContact, BindRequest, UnbindRequest

router = APIRouter(prefix="/api/v1/family", tags=["family"])

# 内存存储（生产环境应改为数据库）
_contacts: dict[str, list[FamilyContact]] = {}


def get_contacts(user_id: str) -> list[FamilyContact]:
    """获取用户绑定的家属列表（供 alert 模块调用）"""
    return _contacts.get(user_id, [])


@router.get("/list")
async def list_contacts(user_id: str):
    """获取用户绑定的所有家属"""
    return {"contacts": _contacts.get(user_id, [])}


@router.post("/bind")
async def bind_contact(req: BindRequest):
    """绑定一位家属"""
    if req.user_id not in _contacts:
        _contacts[req.user_id] = []

    user_contacts = _contacts[req.user_id]

    # 最多 5 位家属
    if len(user_contacts) >= 5:
        raise HTTPException(status_code=400, detail="最多绑定5位家属")

    # 同手机号不可重复绑定
    if any(c.phone == req.phone for c in user_contacts):
        raise HTTPException(status_code=400, detail="该手机号已绑定")

    contact = FamilyContact(
        id=str(uuid.uuid4())[:8],
        name=req.name,
        phone=req.phone,
        bound_at=datetime.now(),
    )
    user_contacts.append(contact)
    return {"contact": contact, "total": len(user_contacts)}


@router.delete("/unbind")
async def unbind_contact(req: UnbindRequest):
    """解绑一位家属"""
    if req.user_id not in _contacts:
        raise HTTPException(status_code=404, detail="无绑定记录")

    before = len(_contacts[req.user_id])
    _contacts[req.user_id] = [c for c in _contacts[req.user_id] if c.id != req.contact_id]

    if len(_contacts[req.user_id]) == before:
        raise HTTPException(status_code=404, detail="未找到该家属")

    return {"message": "已解绑", "total": len(_contacts[req.user_id])}