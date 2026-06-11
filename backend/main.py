"""
健康管家 — 后端服务

启动: uvicorn main:app --reload --host 0.0.0.0 --port 8000
"""
from fastapi import FastAPI, Request
from fastapi.responses import HTMLResponse
from fastapi.templating import Jinja2Templates
from fastapi.middleware.cors import CORSMiddleware
from datetime import datetime

from routers import family, alert

app = FastAPI(title="健康管家 API", version="1.0.0")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(family.router)
app.include_router(alert.router)

# 家属手机号同步：family router 绑定/解绑后更新 alert router 的电话簿
# （简单实现：alert 每次发送时从 family 模块拉取）

templates = Jinja2Templates(directory="templates")


@app.get("/alert/{token}", response_class=HTMLResponse)
async def view_alert_page(request: Request, token: str):
    """家属点击短信链接后看到的H5页面（无需登录）"""
    record = alert._alert_tokens.get(token)

    if not record:
        return HTMLResponse("<h2 style='text-align:center;margin-top:80px'>链接已失效或不存在</h2>", status_code=404)

    if datetime.now() > record.expires_at:
        return HTMLResponse("<h2 style='text-align:center;margin-top:80px'>链接已过期（24小时有效）</h2>", status_code=410)

    return templates.TemplateResponse("alert.html", {
        "request": request,
        "user_name": record.user_id,
        "alert_title": record.alert_title,
        "value": record.value,
        "recorded_at": record.recorded_at,
        "expires_in": "24小时",
    })