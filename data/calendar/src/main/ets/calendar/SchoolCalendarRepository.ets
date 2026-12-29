import { common } from '@kit.AbilityKit';
import { fileIo as fs, fileUri } from '@kit.CoreFileKit';
import { http } from '@kit.NetworkKit';

const CALENDAR_URL: string = 'https://openahu.org/download/xiaoli.jpg';

export interface SchoolCalendarImage {
  path: string;
  uri: string;
  fromCache: boolean;
}

export class SchoolCalendarRepository {
  private static downloadId: number = 0;

  private static async targetPath(context: common.UIAbilityContext): Promise<string> {
    const directory = `${context.filesDir}/images`;
    try { await fs.mkdir(directory, true); } catch (_) {}
    return `${directory}/xiaoli.jpg`;
  }

  private static async valid(path: string): Promise<boolean> {
    try { return (await fs.stat(path)).size > 0; } catch (_) { return false; }
  }

  static async getCalendarImage(context: common.UIAbilityContext, forceRefresh: boolean = false): Promise<SchoolCalendarImage> {
    const path: string = await SchoolCalendarRepository.targetPath(context);
    if (!forceRefresh && await SchoolCalendarRepository.valid(path)) {
      return { path: path, uri: fileUri.getUriFromPath(path), fromCache: true };
    }
    const request = http.createHttp();
    const tempPath: string = `${path}.download.${++SchoolCalendarRepository.downloadId}`;
    try {
      const response = await request.request(CALENDAR_URL, { method: http.RequestMethod.GET,
        expectDataType: http.HttpDataType.ARRAY_BUFFER, connectTimeout: 10_000, readTimeout: 30_000 });
      const code = response.responseCode as number;
      if (code < 200 || code >= 300) throw new Error(`下载校历失败（${code}）`);
      const buffer: ArrayBuffer = response.result as ArrayBuffer;
      if (buffer.byteLength === 0) throw new Error('下载的校历文件为空');
      const file: fs.File = await fs.open(tempPath, fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE | fs.OpenMode.TRUNC);
      try {
        const written: number = await fs.write(file.fd, buffer);
        if (written !== buffer.byteLength) throw new Error('校历文件写入不完整');
      } finally { await fs.close(file); }
      await fs.rename(tempPath, path);
      return { path: path, uri: fileUri.getUriFromPath(path), fromCache: false };
    } catch (error) {
      try { await fs.unlink(tempPath); } catch (_) {}
      if (await SchoolCalendarRepository.valid(path)) {
        return { path: path, uri: fileUri.getUriFromPath(path), fromCache: true };
      }
      throw new Error((error as Error).message ?? '获取校历失败');
    } finally { request.destroy(); }
  }
}
