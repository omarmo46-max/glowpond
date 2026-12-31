import { BadRequestException, Controller, Get, NotFoundException, Param, Post, Res, UploadedFile, UseGuards, UseInterceptors } from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { Throttle } from '@nestjs/throttler';
import { randomUUID } from 'crypto';
import { existsSync } from 'fs';
import { mkdir, rm, writeFile } from 'fs/promises';
import { execFile } from 'child_process';
import { tmpdir } from 'os';
import { promisify } from 'util';
import { resolve } from 'path';
import sharp from 'sharp';
import { Auth } from './core';
import { GetObjectCommand, PutObjectCommand, S3Client } from '@aws-sdk/client-s3';
import { readFile } from 'fs/promises';

// Optional S3 (or R2, MinIO): set S3_BUCKET and keys. Without it files stay on disk.
const bucket = process.env.S3_BUCKET;
const s3 = bucket ? new S3Client({
  region: process.env.S3_REGION || 'auto',
  endpoint: process.env.S3_ENDPOINT || undefined,
  forcePathStyle: !!process.env.S3_ENDPOINT,
}) : null;

async function keep(name: string) {
  await s3?.send(new PutObjectCommand({ Bucket: bucket, Key: name, Body: await readFile(resolve(dir, name)),
    ContentType: name.endsWith('.mp4') ? 'video/mp4' : name.endsWith('.pdf') ? 'application/pdf' : name.endsWith('.txt') ? 'text/plain' : 'image/webp' }));
}

/** Copies a file back to the local cache when this server does not have it. */
async function fetchBack(name: string) {
  if (!s3 || existsSync(resolve(dir, name))) return;
  try {
    const found = await s3.send(new GetObjectCommand({ Bucket: bucket, Key: name }));
    await mkdir(dir, { recursive: true });
    await writeFile(resolve(dir, name), await found.Body!.transformToByteArray());
  } catch (e) {
    console.error('S3 read failed', name, e);
  }
}

const dir = resolve('uploads');
export const imageName = (v: unknown) =>
  typeof v === 'string' && /^[0-9a-f-]{36}\.webp$/.test(v) ? v : null;

export const videoName = (v: unknown) =>
  typeof v === 'string' && /^[0-9a-f-]{36}\.mp4$/.test(v) ? v : null;

export const documentName = (v: unknown) =>
  typeof v === 'string' && /^[0-9a-f-]{36}\.(pdf|txt)$/.test(v) ? v : null;

/** PDF by its header, or plain UTF-8 text. Anything else is refused. */
export function documentKind(data: Buffer): 'pdf' | 'txt' | null {
  if (data.length === 0) return null;
  if (data.toString('ascii', 0, 5) === '%PDF-') return 'pdf';
  if (data.includes(0)) return null;
  try {
    new TextDecoder('utf-8', { fatal: true }).decode(data);
    return 'txt';
  } catch {
    return null;
  }
}

@Controller('media')
export class MediaApi {
  @Post() @UseGuards(Auth)
  @Throttle({ default: { limit: 10, ttl: 60000 } })
  @UseInterceptors(FileInterceptor('file', { limits: { fileSize: 8 * 1024 * 1024, files: 1 } }))
  async upload(@UploadedFile() file?: { buffer: Buffer }) {
    if (!file) throw new BadRequestException('No file');
    await mkdir(dir, { recursive: true });
    const name = `${randomUUID()}.webp`;
    try {
      // Re-encoding rejects non-images and drops metadata such as GPS location.
      await sharp(file.buffer, { limitInputPixels: 40_000_000 })
        .rotate().resize({ width: 1600, height: 1600, fit: 'inside', withoutEnlargement: true })
        .webp({ quality: 82 }).toFile(resolve(dir, name));
    } catch {
      throw new BadRequestException('Not a supported image');
    }
    await keep(name);
    return { name };
  }

  @Post('file') @UseGuards(Auth)
  @Throttle({ default: { limit: 5, ttl: 60000 } })
  @UseInterceptors(FileInterceptor('file', { limits: { fileSize: 5 * 1024 * 1024, files: 1 } }))
  async document(@UploadedFile() file?: { buffer: Buffer }) {
    const kind = file ? documentKind(file.buffer) : null;
    if (!kind) throw new BadRequestException('Only PDF and text files');
    await mkdir(dir, { recursive: true });
    const name = `${randomUUID()}.${kind}`;
    await writeFile(resolve(dir, name), file!.buffer);
    await keep(name);
    return { name };
  }

  @Post('video') @UseGuards(Auth)
  @Throttle({ default: { limit: 3, ttl: 60000 } })
  @UseInterceptors(FileInterceptor('file', { limits: { fileSize: 30 * 1024 * 1024, files: 1 } }))
  async video(@UploadedFile() file?: { buffer: Buffer }) {
    // MP4 and MOV files carry 'ftyp' at byte 4.
    if (!file || file.buffer.toString('ascii', 4, 8) !== 'ftyp') throw new BadRequestException('Not a supported video');
    await mkdir(dir, { recursive: true });
    const name = `${randomUUID()}.mp4`;
    const raw = resolve(tmpdir(), name), out = resolve(dir, name);
    try {
      await writeFile(raw, file.buffer);
      // Re-encoding drops metadata such as GPS location, caps length at 60s and width at 720.
      await promisify(execFile)('ffmpeg', ['-nostdin', '-protocol_whitelist', 'file', '-f', 'mov', '-i', raw,
        '-map', '0:v:0', '-map', '0:a:0?', '-map_metadata', '-1', '-map_chapters', '-1', '-t', '60',
        '-vf', "scale=trunc(min(720\\,iw)/2)*2:-2", '-c:v', 'libx264', '-preset', 'veryfast', '-pix_fmt', 'yuv420p',
        '-c:a', 'aac', '-movflags', '+faststart', out], { timeout: 120000 });
    } catch {
      await rm(out, { force: true });
      throw new BadRequestException('Could not process this video');
    } finally {
      await rm(raw, { force: true });
    }
    await keep(name);
    return { name };
  }

  @Get(':name')
  async get(@Param('name') name: string, @Res() res: any) {
    const safe = imageName(name) ?? videoName(name) ?? documentName(name);
    if (safe) await fetchBack(safe);
    if (!safe || !existsSync(resolve(dir, safe))) throw new NotFoundException();
    // Documents are downloaded, never rendered on this origin.
    if (documentName(safe)) res.set({ 'Content-Disposition': `attachment; filename="${safe}"`, 'X-Content-Type-Options': 'nosniff' });
    res.sendFile(resolve(dir, safe));
  }
}
