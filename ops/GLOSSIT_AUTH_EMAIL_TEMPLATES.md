# Glossit Firebase Auth Email Templates

> **Project:** `abe-beauty-sa-6cc5a`
> **Brand Spec:** `brand/BRAND_GUIDELINES.md` (Warm Luxury Beauty Studio)
> **Support & Reply-To Address:** `support@glossit.co.za`
> **Cities:** Cape Town (CPT) and Johannesburg (JHB)

---

## 1. Firebase Console Setup Steps (`Authentication -> Templates`)

1. Open the Firebase Console for **`abe-beauty-sa-6cc5a`**:
   `https://console.firebase.google.com/project/abe-beauty-sa-6cc5a/authentication/emails`
2. Configure shared **SMTP / Sender Settings** (once custom domain DNS `SPF` and `DKIM` are verified):
   - **Sender name:** `Glossit`
   - **From / Reply-to address:** `support@glossit.co.za`
   - **Action URL (optional custom handler):** Keep default `https://abe-beauty-sa-6cc5a.firebaseapp.com/__/auth/action` until `glossit.co.za` Hosting and Auth Authorised Domains are live.
3. For each template below (**Email address verification**, **Password reset**, **Email address change**):
   - Click the pencil icon to edit the template.
   - Paste the **Subject** and **HTML Message** exactly as written below (preserving Firebase placeholders `%LINK%`, `%DISPLAY_NAME%`, `%EMAIL%`, and `%NEW_EMAIL%`).
   - Save and send a test email to a founder inbox before production rollout.

---

## 2. Locked Brand Tokens Used in Templates

- **Outer Canvas:** Alabaster Cream `#FAF6F5`
- **Card Surface:** Pure White `#FFFFFF` with Warm Border `1px solid #EADCD9`
- **Header Band:** Soft Blush `#F5E6E8`
- **Primary Button:** Dusty Rose `#C87D87` (fallback text link: Deep Rose `#A65E68`)
- **Sub-Caption:** Warm Champagne `#B89278` (`VERIFIED BEAUTY STUDIOS`)
- **Body Ink:** Deep Espresso `#2B2123` (secondary/footer ink: Muted Espresso `#6E5A5D`)
- **Font Stacks:** `'Alex Brush', 'Cormorant Garamond', Georgia, cursive` (wordmark), `'Cormorant Garamond', Georgia, serif` (headings), `'Plus Jakarta Sans', -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif` (body and CTA)

---

## 3. Template 1: Email Address Verification

- **Firebase Template:** `Email address verification`
- **Subject:** `Verify your Glossit email address`
- **Required Placeholders:** `%LINK%`, `%DISPLAY_NAME%`, `%EMAIL%`

```html
<!DOCTYPE html>
<html lang="en-ZA">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>Verify your Glossit email address</title>
</head>
<body style="margin:0; padding:0; background-color:#FAF6F5; font-family:'Plus Jakarta Sans', -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; color:#2B2123;">
  <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0" style="background-color:#FAF6F5; padding:32px 16px;">
    <tr>
      <td align="center">
        <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0" style="max-width:560px; background-color:#FFFFFF; border:1px solid #EADCD9; border-radius:18px; overflow:hidden;">
          <tr>
            <td align="center" style="background-color:#F5E6E8; padding:28px 24px 24px 24px; border-bottom:1px solid #EADCD9;">
              <div style="font-family:'Alex Brush', 'Cormorant Garamond', Georgia, cursive; font-size:40px; line-height:1.1; color:#2B2123; font-weight:400;">Glossit</div>
              <div style="margin-top:6px; font-family:'Plus Jakarta Sans', -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; font-size:11px; letter-spacing:2.4px; text-transform:uppercase; color:#B89278; font-weight:700;">VERIFIED BEAUTY STUDIOS</div>
            </td>
          </tr>
          <tr>
            <td style="padding:32px 28px 28px 28px;">
              <h1 style="margin:0 0 14px 0; font-family:'Cormorant Garamond', Georgia, serif; font-size:28px; line-height:1.2; font-weight:700; color:#2B2123;">Welcome to Glossit</h1>
              <p style="margin:0 0 14px 0; font-size:15px; line-height:1.6; color:#2B2123;">Hi %DISPLAY_NAME%,</p>
              <p style="margin:0 0 22px 0; font-size:15px; line-height:1.6; color:#6E5A5D;">Please confirm that <strong style="color:#2B2123;">%EMAIL%</strong> belongs to you so we can keep your Glossit account, studio bookings, and wallet credits protected.</p>
              <table role="presentation" cellspacing="0" cellpadding="0" border="0" style="margin:0 0 24px 0;">
                <tr>
                  <td align="center" style="background-color:#C87D87; border-radius:14px;">
                    <a href="%LINK%" target="_blank" rel="noopener noreferrer" style="display:inline-block; padding:14px 28px; font-family:'Plus Jakarta Sans', -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; font-size:15px; font-weight:700; color:#FFFFFF; text-decoration:none;">Verify Email Address</a>
                  </td>
                </tr>
              </table>
              <p style="margin:0 0 8px 0; font-size:13px; line-height:1.5; color:#6E5A5D;">If the button above does not open, copy and paste this link into your browser:</p>
              <p style="margin:0 0 20px 0; font-size:12px; line-height:1.5; word-break:break-all;">
                <a href="%LINK%" style="color:#A65E68; text-decoration:underline;">%LINK%</a>
              </p>
              <p style="margin:0; font-size:13px; line-height:1.5; color:#6E5A5D;">If you did not create a Glossit account, you can safely ignore this message.</p>
            </td>
          </tr>
          <tr>
            <td style="padding:18px 28px 24px 28px; border-top:1px solid #EADCD9; background-color:#FAF6F5;">
              <p style="margin:0 0 6px 0; font-size:12px; line-height:1.5; color:#6E5A5D;">Glossit South Africa: Verified commercial studios and partner salons in Cape Town and Johannesburg.</p>
              <p style="margin:0; font-size:12px; line-height:1.5; color:#6E5A5D;">Questions? Contact <a href="mailto:support@glossit.co.za" style="color:#A65E68; text-decoration:underline;">support@glossit.co.za</a></p>
            </td>
          </tr>
        </table>
      </td>
    </tr>
  </table>
</body>
</html>
```

---

## 4. Template 2: Password Reset

- **Firebase Template:** `Password reset`
- **Subject:** `Reset your Glossit password`
- **Required Placeholders:** `%LINK%`, `%EMAIL%`

```html
<!DOCTYPE html>
<html lang="en-ZA">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>Reset your Glossit password</title>
</head>
<body style="margin:0; padding:0; background-color:#FAF6F5; font-family:'Plus Jakarta Sans', -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; color:#2B2123;">
  <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0" style="background-color:#FAF6F5; padding:32px 16px;">
    <tr>
      <td align="center">
        <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0" style="max-width:560px; background-color:#FFFFFF; border:1px solid #EADCD9; border-radius:18px; overflow:hidden;">
          <tr>
            <td align="center" style="background-color:#F5E6E8; padding:28px 24px 24px 24px; border-bottom:1px solid #EADCD9;">
              <div style="font-family:'Alex Brush', 'Cormorant Garamond', Georgia, cursive; font-size:40px; line-height:1.1; color:#2B2123; font-weight:400;">Glossit</div>
              <div style="margin-top:6px; font-family:'Plus Jakarta Sans', -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; font-size:11px; letter-spacing:2.4px; text-transform:uppercase; color:#B89278; font-weight:700;">VERIFIED BEAUTY STUDIOS</div>
            </td>
          </tr>
          <tr>
            <td style="padding:32px 28px 28px 28px;">
              <h1 style="margin:0 0 14px 0; font-family:'Cormorant Garamond', Georgia, serif; font-size:28px; line-height:1.2; font-weight:700; color:#2B2123;">Reset Your Password</h1>
              <p style="margin:0 0 16px 0; font-size:15px; line-height:1.6; color:#6E5A5D;">We received a request to reset the password for your Glossit account (<strong style="color:#2B2123;">%EMAIL%</strong>).</p>
              <table role="presentation" cellspacing="0" cellpadding="0" border="0" style="margin:0 0 24px 0;">
                <tr>
                  <td align="center" style="background-color:#C87D87; border-radius:14px;">
                    <a href="%LINK%" target="_blank" rel="noopener noreferrer" style="display:inline-block; padding:14px 28px; font-family:'Plus Jakarta Sans', -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; font-size:15px; font-weight:700; color:#FFFFFF; text-decoration:none;">Choose a New Password</a>
                  </td>
                </tr>
              </table>
              <p style="margin:0 0 8px 0; font-size:13px; line-height:1.5; color:#6E5A5D;">If the button above does not open, copy and paste this link into your browser:</p>
              <p style="margin:0 0 20px 0; font-size:12px; line-height:1.5; word-break:break-all;">
                <a href="%LINK%" style="color:#A65E68; text-decoration:underline;">%LINK%</a>
              </p>
              <p style="margin:0; font-size:13px; line-height:1.5; color:#6E5A5D;">If you did not request a password reset, your password has not changed. Please let us know at <a href="mailto:support@glossit.co.za" style="color:#A65E68; text-decoration:underline;">support@glossit.co.za</a> if you did not authorise this request.</p>
            </td>
          </tr>
          <tr>
            <td style="padding:18px 28px 24px 28px; border-top:1px solid #EADCD9; background-color:#FAF6F5;">
              <p style="margin:0 0 6px 0; font-size:12px; line-height:1.5; color:#6E5A5D;">Glossit South Africa: Verified commercial studios and partner salons in Cape Town and Johannesburg.</p>
              <p style="margin:0; font-size:12px; line-height:1.5; color:#6E5A5D;">Need help? Email <a href="mailto:support@glossit.co.za" style="color:#A65E68; text-decoration:underline;">support@glossit.co.za</a></p>
            </td>
          </tr>
        </table>
      </td>
    </tr>
  </table>
</body>
</html>
```

---

## 5. Template 3: Email Address Change

- **Firebase Template:** `Email address change`
- **Subject:** `Confirm your updated Glossit email address`
- **Required Placeholders:** `%LINK%`, `%EMAIL%`, `%NEW_EMAIL%`

```html
<!DOCTYPE html>
<html lang="en-ZA">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>Confirm your updated Glossit email address</title>
</head>
<body style="margin:0; padding:0; background-color:#FAF6F5; font-family:'Plus Jakarta Sans', -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; color:#2B2123;">
  <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0" style="background-color:#FAF6F5; padding:32px 16px;">
    <tr>
      <td align="center">
        <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0" style="max-width:560px; background-color:#FFFFFF; border:1px solid #EADCD9; border-radius:18px; overflow:hidden;">
          <tr>
            <td align="center" style="background-color:#F5E6E8; padding:28px 24px 24px 24px; border-bottom:1px solid #EADCD9;">
              <div style="font-family:'Alex Brush', 'Cormorant Garamond', Georgia, cursive; font-size:40px; line-height:1.1; color:#2B2123; font-weight:400;">Glossit</div>
              <div style="margin-top:6px; font-family:'Plus Jakarta Sans', -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; font-size:11px; letter-spacing:2.4px; text-transform:uppercase; color:#B89278; font-weight:700;">VERIFIED BEAUTY STUDIOS</div>
            </td>
          </tr>
          <tr>
            <td style="padding:32px 28px 28px 28px;">
              <h1 style="margin:0 0 14px 0; font-family:'Cormorant Garamond', Georgia, serif; font-size:28px; line-height:1.2; font-weight:700; color:#2B2123;">Email Address Change</h1>
              <p style="margin:0 0 14px 0; font-size:15px; line-height:1.6; color:#6E5A5D;">A request was made to change your Glossit sign-in email from <strong style="color:#2B2123;">%EMAIL%</strong> to <strong style="color:#2B2123;">%NEW_EMAIL%</strong>.</p>
              <p style="margin:0 0 22px 0; font-size:15px; line-height:1.6; color:#6E5A5D;">If you requested this update, confirm below. If you did not authorise this change, use the link below to secure your account and restore your previous email address.</p>
              <table role="presentation" cellspacing="0" cellpadding="0" border="0" style="margin:0 0 24px 0;">
                <tr>
                  <td align="center" style="background-color:#C87D87; border-radius:14px;">
                    <a href="%LINK%" target="_blank" rel="noopener noreferrer" style="display:inline-block; padding:14px 28px; font-family:'Plus Jakarta Sans', -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; font-size:15px; font-weight:700; color:#FFFFFF; text-decoration:none;">Review Email Change</a>
                  </td>
                </tr>
              </table>
              <p style="margin:0 0 8px 0; font-size:13px; line-height:1.5; color:#6E5A5D;">If the button above does not open, copy and paste this link into your browser:</p>
              <p style="margin:0 0 20px 0; font-size:12px; line-height:1.5; word-break:break-all;">
                <a href="%LINK%" style="color:#A65E68; text-decoration:underline;">%LINK%</a>
              </p>
              <p style="margin:0; font-size:13px; line-height:1.5; color:#6E5A5D;">For urgent account help, email <a href="mailto:support@glossit.co.za" style="color:#A65E68; text-decoration:underline;">support@glossit.co.za</a> immediately.</p>
            </td>
          </tr>
          <tr>
            <td style="padding:18px 28px 24px 28px; border-top:1px solid #EADCD9; background-color:#FAF6F5;">
              <p style="margin:0 0 6px 0; font-size:12px; line-height:1.5; color:#6E5A5D;">Glossit South Africa: Verified commercial studios and partner salons in Cape Town and Johannesburg.</p>
              <p style="margin:0; font-size:12px; line-height:1.5; color:#6E5A5D;">Contact: <a href="mailto:support@glossit.co.za" style="color:#A65E68; text-decoration:underline;">support@glossit.co.za</a></p>
            </td>
          </tr>
        </table>
      </td>
    </tr>
  </table>
</body>
</html>
```
