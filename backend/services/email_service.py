"""
邮件服务 — QQ邮箱 SMTP

准备条件：
  1. 一个 QQ 邮箱作为发件箱
  2. 在 QQ邮箱设置 → 账户 → POP3/SMTP 服务 中开启 SMTP
  3. 获取"授权码"（不是QQ密码！）

启动时设置环境变量：
  export SMTP_USER="你的QQ号@qq.com"
  export SMTP_PASS="你的QQ邮箱授权码"
"""

import os
import smtplib
from email.mime.text import MIMEText
from email.mime.multipart import MIMEMultipart


async def send_email(to_email: str, subject: str, html_body: str) -> bool:
    """
    发送 HTML 邮件。

    当前配置为 QQ邮箱 SMTP，换成其他邮箱只需改 SMTP_HOST 和 SMTP_PORT。
    """
    smtp_user = os.environ.get('SMTP_USER', '')
    smtp_pass = os.environ.get('SMTP_PASS', '')

    if not smtp_user or not smtp_pass:
        print(f"\n[EMAIL] 未配置 SMTP_USER/SMTP_PASS 环境变量")
        print(f"[EMAIL] 收件人: {to_email}")
        print(f"[EMAIL] 主题: {subject}")
        print(f"[EMAIL] 内容: {html_body[:200]}...\n")
        return False  # Stub 模式：不报错，打印控制台

    msg = MIMEMultipart('alternative')
    msg['From'] = smtp_user
    msg['To'] = to_email
    msg['Subject'] = subject
    msg.attach(MIMEText(html_body, 'html', 'utf-8'))

    try:
        server = smtplib.SMTP_SSL('smtp.qq.com', 465)
        server.login(smtp_user, smtp_pass)
        server.sendmail(smtp_user, [to_email], msg.as_string())
        server.quit()
        print(f"[EMAIL] 已发送 → {to_email}")
        return True
    except Exception as e:
        print(f"[EMAIL] 发送失败: {e}")
        return False