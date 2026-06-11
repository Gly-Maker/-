from pydantic import BaseModel
from typing import Optional, List
from datetime import datetime


class FamilyContact(BaseModel):
    id: str
    name: str
    phone: str
    bound_at: datetime


class BindRequest(BaseModel):
    user_id: str
    name: str
    phone: str


class UnbindRequest(BaseModel):
    user_id: str
    contact_id: str


class SmsAlertRequest(BaseModel):
    user_id: str
    user_name: str
    alert_type: str  # 'bp_high' | 'bp_low' | 'bs_high' | 'bs_low'
    alert_title: str
    value: str  # e.g. "152/95 mmHg" or "8.2 mmol/L"
    recorded_at: str


class AlertToken(BaseModel):
    token: str
    user_id: str
    alert_type: str
    alert_title: str
    value: str
    recorded_at: str
    expires_at: datetime