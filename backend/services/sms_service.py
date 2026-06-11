"""
短信服务 — 当前为 Stub 实现
接入真实短信网关时，替换 send_sms 方法即可：
  - 阿里云短信: pip install alibabacloud_dysmsapi20170525
  - 腾讯云短信: pip install tencentcloud-sdk-python
"""


async def send_sms(phone: str, content: str) -> bool:
    """
    发送短信。

    当前 Stub：打印到控制台。
    接入真实网关时需配置：
      - 短信签名（如"健康管家"）
      - 短信模板 ID
      - AccessKey / SecretKey（不要硬编码，用环境变量）
    """
    print(f"\n{'='*50}")
    print(f"[SMS] 收件人: {phone}")
    print(f"[SMS] 内容: {content}")
    print(f"{'='*50}\n")
    return True