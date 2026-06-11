from pydantic import BaseModel, field_validator
from typing import Optional, List
from datetime import datetime
import re


class FamilyContact(BaseModel):
    id: str
    name: str
    email: str
    bound_at: datetime


class BindRequest(BaseModel):
    user_id: str
    name: str
    email: str

    @field_validator('email')
    @classmethod
    def validate_email(cls, v: str):
        if not re.match(r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$', v):
            raise ValueError('邮箱格式不正确')
        return v


class UnbindRequest(BaseModel):
    user_id: str
    contact_id: str


class AlertRequest(BaseModel):
    user_id: str
    user_name: str
    alert_title: str
    value: str
    recorded_at: str


class AlertToken(BaseModel):
    token: str
    user_id: str
    alert_title: str
    value: str
    recorded_at: str
    expires_at: datetime