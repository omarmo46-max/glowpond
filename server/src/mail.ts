import { createTransport } from 'nodemailer';

/** Sends through SMTP_URL. Without it the message is printed, for local development only. */
export async function sendMail(to: string, subject: string, text: string) {
  if (!process.env.SMTP_URL) {
    if (process.env.NODE_ENV === 'production') throw new Error('SMTP_URL is not set');
    console.log(`[mail to ${to}] ${subject}: ${text}`);
    return;
  }
  await createTransport(process.env.SMTP_URL).sendMail({ from: process.env.MAIL_FROM, to, subject, text });
}
