"""
Email Service — sends registration lifecycle emails.

Works WITHOUT email configured (emails_enabled=False in config) —
it just logs what it would send instead of crashing.

Supports both deployment models:
  - Model A (self_hosted): welcome email contains Docker setup instructions
  - Model B (cloud):       welcome email contains app login URL + credentials

To enable real emails:
  1. Create a Gmail account (e.g. docscope.notify@gmail.com)
  2. Enable 2FA → generate App Password (myaccount.google.com/apppasswords)
  3. Add to .env:
       SMTP_USERNAME=docscope.notify@gmail.com
       SMTP_PASSWORD=xxxx-xxxx-xxxx-xxxx
       SMTP_FROM_EMAIL=docscope.notify@gmail.com
       EMAILS_ENABLED=true
"""

import smtplib
import logging
from email.mime.text import MIMEText
from email.mime.multipart import MIMEMultipart

from config import get_settings

logger = logging.getLogger(__name__)
settings = get_settings()


def _send_email(to_email: str, subject: str, html_body: str) -> bool:
    """Core send function. Returns True on success, False on failure."""
    if not settings.emails_enabled:
        logger.info(
            f"[EMAIL DISABLED] Would send to {to_email}: {subject}"
        )
        return False

    try:
        msg = MIMEMultipart("alternative")
        msg["Subject"] = subject
        msg["From"] = f"{settings.smtp_from_name} <{settings.smtp_from_email}>"
        msg["To"] = to_email

        msg.attach(MIMEText(html_body, "html"))

        with smtplib.SMTP(settings.smtp_host, settings.smtp_port) as server:
            server.ehlo()
            server.starttls()
            server.login(settings.smtp_username, settings.smtp_password)
            server.sendmail(settings.smtp_from_email, to_email, msg.as_string())

        logger.info(f"[EMAIL SENT] To: {to_email} | Subject: {subject}")
        return True

    except Exception as e:
        logger.error(f"[EMAIL FAILED] To: {to_email} | Error: {e}")
        return False


# ─── Email Templates ──────────────────────────────────────────────────────────

def send_registration_received(admin_email: str, admin_name: str, company_name: str) -> bool:
    """Sent to applicant right after they submit the registration form."""
    subject = f"DocScope — We received your request for {company_name}"
    html = f"""
    <div style="font-family:Arial,sans-serif;max-width:600px;margin:0 auto;">
      <h2 style="color:#6366F1;">DocScope Registration Request Received</h2>
      <p>Hi {admin_name},</p>
      <p>Thank you for requesting access to <strong>DocScope</strong> for <strong>{company_name}</strong>.</p>
      <p>Our team ({settings.owner_name}) will review your request within <strong>1–3 business days</strong>
         and send you an approval or follow-up email.</p>
      <hr style="border:1px solid #eee;"/>
      <h3>What happens next?</h3>
      <ol>
        <li>We review your request</li>
        <li>If approved, you get setup instructions + login credentials</li>
        <li>Your team can start uploading documents and querying the AI</li>
      </ol>
      <p style="color:#666;font-size:12px;">
        Questions? Reply to this email or contact {settings.owner_email}
      </p>
      <p style="color:#6366F1;font-weight:bold;">— The DocScope Team</p>
    </div>
    """
    return _send_email(admin_email, subject, html)


def send_registration_approved_with_license(
    admin_email: str,
    admin_name: str,
    company_name: str,
    admin_username: str,
    admin_password: str,
    license_key: str,
    download_link: str = "",
    plan_tier: str = "enterprise",
    days_valid: int = 365,
    deployment_model: str = "self_hosted",
    login_url: str = "http://localhost:3000",
) -> bool:
    """
    Comprehensive Welcome & Delivery Email with Offline License Key, Admin Credentials,
    and 1-Click Launch Instructions.
    """
    subject = f"DocScope Enterprise — Welcome Package & License Key for {company_name} 🎉"
    tier_label = plan_tier.upper()

    download_section = ""
    if download_link and download_link.strip():
        download_section = f"""
        <div style="background:#0f172a;border:1px solid #1e293b;border-radius:8px;padding:16px;margin:16px 0;">
          <h4 style="color:#38bdf8;margin:0 0 8px 0;font-size:14px;">📦 1. Download Your Turnkey Enterprise Package</h4>
          <p style="color:#cbd5e1;font-size:13px;margin:0 0 12px 0;">
            Download the pre-packaged sovereign offline system (contains 1-click desktop launchers):
          </p>
          <a href="{download_link.strip()}" target="_blank" style="display:inline-block;background:#059669;color:#ffffff;text-decoration:none;font-weight:bold;padding:10px 18px;border-radius:6px;font-size:13px;">
            📥 Download DocScope-Enterprise-v2.zip
          </a>
        </div>
        """

    html = f"""
    <!DOCTYPE html>
    <html>
    <head>
      <meta charset="utf-8">
      <style>
        body {{ font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif; background-color: #0b0f19; color: #f1f5f9; margin: 0; padding: 20px; }}
        .card {{ max-width: 620px; margin: 0 auto; background: #131b2e; border: 1px solid #1e293b; border-radius: 12px; padding: 24px; box-shadow: 0 10px 25px rgba(0,0,0,0.5); }}
        .badge {{ display: inline-block; padding: 4px 10px; border-radius: 9999px; font-size: 11px; font-weight: bold; background: rgba(56,189,248,0.15); color: #38bdf8; text-transform: uppercase; }}
        .code-box {{ background: #020617; border: 1px solid #1e293b; border-radius: 8px; padding: 12px; font-family: 'Courier New', Courier, monospace; font-size: 12px; color: #a5b4fc; word-break: break-all; margin: 8px 0; }}
        .cred-item {{ margin: 6px 0; color: #e2e8f0; font-size: 13px; }}
        .step-list {{ color: #cbd5e1; font-size: 13px; padding-left: 20px; line-height: 1.6; }}
      </style>
    </head>
    <body>
      <div class="card">
        <div style="display:flex;align-items:center;justify-content:space-between;margin-bottom:16px;">
          <h2 style="color:#6366f1;margin:0;font-size:20px;">DocScope Sovereign Intelligence</h2>
          <span class="badge">{tier_label} ON-PREMISE</span>
        </div>

        <p style="color:#94a3b8;font-size:14px;margin-top:0;">
          Welcome, <strong>{admin_name}</strong>! Your organization <strong>{company_name}</strong> has been provisioned. Below are your official enterprise access keys and deployment package.
        </p>

        {download_section}

        <div style="background:#0f172a;border:1px solid #1e293b;border-radius:8px;padding:16px;margin:16px 0;">
          <h4 style="color:#38bdf8;margin:0 0 8px 0;font-size:14px;">🔑 2. Your Cryptographic Enterprise License Key</h4>
          <p style="color:#94a3b8;font-size:12px;margin:0 0 6px 0;">
            Valid for: <strong>{days_valid} Days</strong> | Sovereign HMAC-SHA256 Signed
          </p>
          <div class="code-box">{license_key}</div>
        </div>

        <div style="background:#0f172a;border:1px solid #1e293b;border-radius:8px;padding:16px;margin:16px 0;">
          <h4 style="color:#38bdf8;margin:0 0 8px 0;font-size:14px;">🔐 3. Organization Admin Credentials</h4>
          <div class="cred-item">Portal URL: <strong style="color:#38bdf8;">{login_url}</strong></div>
          <div class="cred-item">Admin Username: <strong style="color:#f8fafc;">{admin_username}</strong></div>
          <div class="cred-item">Master Password: <strong style="color:#f8fafc;">{admin_password}</strong></div>
          <p style="color:#fbbf24;font-size:11px;margin:8px 0 0 0;">⚠️ Please store this password securely and change it upon first login.</p>
        </div>

        <div style="margin:16px 0;">
          <h4 style="color:#f8fafc;margin:0 0 8px 0;font-size:14px;">🚀 4. Simple 3-Step Setup (Zero Technical Commands)</h4>
          <ol class="step-list">
            <li><strong>Extract:</strong> Unzip <code>DocScope-Enterprise-v2.zip</code> on your host machine or server.</li>
            <li><strong>Start:</strong> Double-click <code style="color:#38bdf8;">DocScope-Start.bat</code> (or <code style="color:#38bdf8;">DocScope-Start-Silent.vbs</code>). It starts Docker automatically without terminal windows.</li>
            <li><strong>Access:</strong> Your browser opens to <code style="color:#38bdf8;">{login_url}</code>. Log in with your admin credentials above and start querying!</li>
          </ol>
        </div>

        <hr style="border:none;border-top:1px solid #1e293b;margin:20px 0;"/>
        <p style="color:#64748b;font-size:12px;margin:0;">
          Need dedicated onboarding assistance? Reply directly to this email or contact <strong>{settings.owner_email}</strong>.<br/>
          &copy; 2026 DocScope Sovereign Document Intelligence. Air-gapped & Multi-Tenant Protected.
        </p>
      </div>
    </body>
    </html>
    """
    return _send_email(admin_email, subject, html)


def send_registration_approved_self_hosted(
    admin_email: str,
    admin_name: str,
    company_name: str,
    admin_username: str,
    admin_password: str,
) -> bool:
    """
    Sent on approval for Model A (self-hosted).
    Includes Docker setup instructions — company runs DocScope on their own server.
    """
    subject = f"DocScope — Your workspace for {company_name} is approved! 🎉"
    html = f"""
    <div style="font-family:Arial,sans-serif;max-width:600px;margin:0 auto;">
      <h2 style="color:#6366F1;">Welcome to DocScope, {admin_name}!</h2>
      <p>Your registration for <strong>{company_name}</strong> has been approved.</p>

      <div style="background:#f0f0ff;border-left:4px solid #6366F1;padding:16px;margin:20px 0;">
        <h3 style="margin:0 0 8px 0;">Your Admin Credentials</h3>
        <p style="margin:4px 0;">Username: <strong>{admin_username}</strong></p>
        <p style="margin:4px 0;">Password: <strong>{admin_password}</strong></p>
        <p style="color:#e55;font-size:12px;">⚠️ Change your password after first login.</p>
      </div>

      <h3>Setup Instructions (Self-Hosted)</h3>
      <p>DocScope runs on <strong>your own server</strong> — your documents never leave your infrastructure.</p>
      <ol>
        <li>Install <a href="https://docs.docker.com/get-docker/">Docker Desktop</a> on your server</li>
        <li>Download the DocScope package (we will send you the link separately)</li>
        <li>Run: <code style="background:#eee;padding:2px 6px;">docker compose up -d</code></li>
        <li>Open your browser at <code>http://YOUR-SERVER-IP:3000</code></li>
        <li>Login with the credentials above</li>
        <li>Upload your documents and start querying!</li>
      </ol>

      <p>Need help? Contact {settings.owner_name} at {settings.owner_email}</p>
      <p style="color:#6366F1;font-weight:bold;">— The DocScope Team</p>
    </div>
    """
    return _send_email(admin_email, subject, html)


def send_registration_approved_cloud(
    admin_email: str,
    admin_name: str,
    company_name: str,
    admin_username: str,
    admin_password: str,
    login_url: str,
) -> bool:
    """
    Sent on approval for Model B (cloud-hosted).
    Company logs straight into the hosted app — no setup needed.
    """
    subject = f"DocScope — Your workspace for {company_name} is live! 🎉"
    html = f"""
    <div style="font-family:Arial,sans-serif;max-width:600px;margin:0 auto;">
      <h2 style="color:#6366F1;">Welcome to DocScope, {admin_name}!</h2>
      <p>Your workspace for <strong>{company_name}</strong> is now live and ready to use.</p>

      <div style="background:#f0f0ff;border-left:4px solid #6366F1;padding:16px;margin:20px 0;">
        <h3 style="margin:0 0 8px 0;">Login Details</h3>
        <p style="margin:4px 0;">App URL: <a href="{login_url}">{login_url}</a></p>
        <p style="margin:4px 0;">Username: <strong>{admin_username}</strong></p>
        <p style="margin:4px 0;">Password: <strong>{admin_password}</strong></p>
        <p style="color:#e55;font-size:12px;">⚠️ Change your password after first login.</p>
      </div>

      <h3>Getting Started</h3>
      <ol>
        <li>Login at the URL above</li>
        <li>Go to <strong>Documents</strong> → upload your company files (PDF, Word, CSV)</li>
        <li>Go to <strong>Query</strong> → ask questions about your documents</li>
        <li>Go to <strong>Users</strong> → invite your team members</li>
      </ol>

      <p>Need help? Contact {settings.owner_name} at {settings.owner_email}</p>
      <p style="color:#6366F1;font-weight:bold;">— The DocScope Team</p>
    </div>
    """
    return _send_email(admin_email, subject, html)


def send_registration_rejected(
    admin_email: str,
    admin_name: str,
    company_name: str,
    reason: str = "",
) -> bool:
    """Sent when owner rejects a registration request."""
    subject = f"DocScope — Update on your registration request for {company_name}"
    reason_html = f"<p><strong>Reason:</strong> {reason}</p>" if reason else ""
    html = f"""
    <div style="font-family:Arial,sans-serif;max-width:600px;margin:0 auto;">
      <h2 style="color:#6366F1;">DocScope Registration Update</h2>
      <p>Hi {admin_name},</p>
      <p>Thank you for your interest in DocScope for <strong>{company_name}</strong>.</p>
      <p>After review, we are unable to approve your request at this time.</p>
      {reason_html}
      <p>If you believe this is an error or would like to discuss further,
         please contact {settings.owner_name} at {settings.owner_email}.</p>
      <p>You are welcome to reapply in the future.</p>
      <p style="color:#6366F1;font-weight:bold;">— The DocScope Team</p>
    </div>
    """
    return _send_email(admin_email, subject, html)


def send_new_registration_notification_to_owner(
    company_name: str,
    industry: str,
    admin_name: str,
    admin_email: str,
    employee_count: str,
    deployment_model: str,
    plan_requested: str,
    use_case: str,
    request_id: int,
) -> bool:
    """
    Sent to the platform owner (faizan) when a new registration comes in.
    Contains approve/reject links (for Model B) or instructions.
    """
    subject = f"[DocScope] New Registration Request — {company_name}"
    approve_url = f"{settings.api_base_url}/owner/requests/{request_id}/approve"
    reject_url  = f"{settings.api_base_url}/owner/requests/{request_id}/reject"
    html = f"""
    <div style="font-family:Arial,sans-serif;max-width:600px;margin:0 auto;">
      <h2 style="color:#6366F1;">New DocScope Registration Request</h2>
      <table style="width:100%;border-collapse:collapse;">
        <tr><td style="padding:6px;color:#666;">Company</td><td><strong>{company_name}</strong></td></tr>
        <tr style="background:#f9f9f9;"><td style="padding:6px;color:#666;">Industry</td><td>{industry}</td></tr>
        <tr><td style="padding:6px;color:#666;">Contact</td><td>{admin_name} ({admin_email})</td></tr>
        <tr style="background:#f9f9f9;"><td style="padding:6px;color:#666;">Employees</td><td>{employee_count}</td></tr>
        <tr><td style="padding:6px;color:#666;">Deployment</td><td>{deployment_model}</td></tr>
        <tr style="background:#f9f9f9;"><td style="padding:6px;color:#666;">Plan</td><td>{plan_requested}</td></tr>
        <tr><td style="padding:6px;color:#666;">Use Case</td><td>{use_case or 'Not specified'}</td></tr>
      </table>
      <br/>
      <p><strong>Action required:</strong> Review this request in your Owner Dashboard
         or use the API directly.</p>
      <p style="color:#666;font-size:12px;">
        Request ID: #{request_id} | Review at your Owner dashboard → Requests tab
      </p>
      <p style="color:#6366F1;font-weight:bold;">— DocScope System</p>
    </div>
    """
    return _send_email(settings.owner_email, subject, html)
