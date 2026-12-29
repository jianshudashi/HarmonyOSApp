// utils/FileUtil.ets

import fs from '@ohos.file.fs'
import { BusinessError } from '@ohos.base'
import util from '@ohos.util'

// ============================================================
// 1. 文件读写（核心）
// ============================================================

/**
 * 从文件 URI 读取内容为 ArrayBuffer
 */
export async function readFileToArrayBuffer(uri: string): Promise<ArrayBuffer> {
  let file: fs.File | null = null
  try {
    file = await fs.open(uri, fs.OpenMode.READ_ONLY)
    const fileSize: number = (await fs.stat(uri)).size

    if (fileSize === 0) {
      throw new Error('文件为空')
    }

    const buffer: ArrayBuffer = new ArrayBuffer(fileSize)
    const readLen: number = await fs.read(file.fd, buffer, {
      offset: 0,
      length: fileSize
    })

    if (readLen !== fileSize) {
      throw new Error(`读取不完整：预期 ${fileSize} 字节，实际 ${readLen} 字节`)
    }

    return buffer
  } catch (err) {
    const error: BusinessError = err as BusinessError
    throw new Error(`读取文件失败: ${error.message || String(err)}`)
  } finally {
    if (file) {
      await fs.close(file)
    }
  }
}

/**
 * 将 ArrayBuffer 数据保存到文件
 * 用于导出下载的文件
 *
 * @param uri 目标文件 URI
 * @param data 要写入的数据
 */
export async function saveArrayBufferToFile(uri: string, data: ArrayBuffer): Promise<void> {
  let file: fs.File | null = null
  try {
    // 1. 创建或覆盖文件（读写模式）
    // ✅ 修正：TRUNCATE → TRUNC（鸿蒙枚举值）
    file = fs.openSync(uri, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC)

    // 2. 写入数据
    const writeLen: number = fs.writeSync(file.fd, data, {
      offset: 0,
      length: data.byteLength
    })

    if (writeLen !== data.byteLength) {
      // ✅ 修正：使用反引号模板字符串
      throw new Error(`写入不完整：预期 ${data.byteLength} 字节，实际 ${writeLen} 字节`)
    }

    // 3. 刷新缓冲区（确保数据落盘）
    fs.fsyncSync(file.fd)
  } catch (err) {
    const error: BusinessError = err as BusinessError
    // ✅ 修正：使用反引号模板字符串
    throw new Error(`保存文件失败: ${error.message || String(err)}`)
  } finally {
    if (file) {
      fs.closeSync(file)
    }
  }
}
/**
 * 读取文件并返回为字符串
 */
export async function readFileToString(uri: string, encoding: string = 'utf-8'): Promise<string> {
  const buffer: ArrayBuffer = await readFileToArrayBuffer(uri)
  const decoder: util.TextDecoder = util.TextDecoder.create(encoding)
  return decoder.decode(new Uint8Array(buffer), { stream: false })
}

/**
 * 将字符串保存到文件
 */
export async function saveStringToFile(uri: string, content: string, encoding: string = 'utf-8'): Promise<void> {
  const encoder: util.TextEncoder = new util.TextEncoder()
  const uint8Array: Uint8Array = encoder.encode(content)
  const buffer: ArrayBuffer = uint8Array.buffer as ArrayBuffer
  await saveArrayBufferToFile(uri, buffer)
}


// ============================================================
// 2. 文件信息
// ============================================================

export interface ParsedPath {
  name: string
  extension: string
}

export interface FileInfo {
  name: string
  baseName: string
  extension: string
  size: number
  uri: string
}

export function parseFilePath(path: string): ParsedPath {
  let fileName = path.split('/').pop() || ''

  const queryIndex = fileName.indexOf('?')
  if (queryIndex !== -1) {
    fileName = fileName.substring(0, queryIndex)
  }

  const dotIndex = fileName.lastIndexOf('.')
  if (dotIndex === -1 || dotIndex === 0) {
    return { name: fileName, extension: '' }
  }

  return {
    name: fileName,
    extension: fileName.substring(dotIndex + 1).toLowerCase()
  }
}

export function getFileInfo(uri: string): FileInfo {
  const stat = fs.statSync(uri)
  const parsed = parseFilePath(uri)
  const name = parsed.name
  const extension = parsed.extension

  const baseName = extension ? name.substring(0, name.lastIndexOf('.')) : name

  return {
    name: name,
    baseName: baseName,
    extension: extension,
    size: stat.size,
    uri: uri
  }
}

export function getFileExtension(fileName: string): string {
  return parseFilePath(fileName).extension
}

export function getFileName(filePath: string): string {
  return parseFilePath(filePath).name
}

export function getBaseName(filePath: string): string {
  const parsed = parseFilePath(filePath)
  const name = parsed.name
  const extension = parsed.extension

  const dotIndex = name.lastIndexOf('.')
  if (dotIndex === -1 || dotIndex === 0) {
    return name
  }
  return name.substring(0, dotIndex)
}


// ============================================================
// 3. 文件类型判断
// ============================================================

export function isOfdFile(fileName: string): boolean {
  return getFileExtension(fileName) === 'ofd'
}

export function isPdfFile(fileName: string): boolean {
  return getFileExtension(fileName) === 'pdf'
}

export function isSupportedDocument(fileName: string): boolean {
  const ext = getFileExtension(fileName)
  return ext === 'ofd' || ext === 'pdf'
}

export function ensureExtension(fileName: string, ext: string): string {
  const currentExt = getFileExtension(fileName)
  if (currentExt === ext.toLowerCase()) {
    return fileName
  }
  const baseName = currentExt ? fileName.substring(0, fileName.lastIndexOf('.')) : fileName
  return `${baseName}.${ext}`
}


// ============================================================
// 4. ID 生成器
// ============================================================

export function generateId(): string {
  const timestamp = Date.now()
  const random = Math.random().toString(36).substring(2, 8)
  return `el-${timestamp}-${random}`
}

export function generateShortId(length: number = 8): string {
  return Math.random().toString(36).substring(2, 2 + length)
}


// ============================================================
// 5. URI 辅助
// ============================================================

export function isValidFileUri(uri: string): boolean {
  if (!uri) return false
  try {
    const stat = fs.statSync(uri)
    return stat.isFile()
  } catch {
    return false
  }
}

export function fileExists(uri: string): boolean {
  try {
    const stat = fs.statSync(uri)
    return stat.isFile()
  } catch {
    return false
  }
}

export function getFileSize(uri: string): number {
  try {
    const stat = fs.statSync(uri)
    return stat.size
  } catch {
    return -1
  }
}

export function createTempFilePath(baseName: string, extension: string, cacheDir?: string): string {
  const timestamp = Date.now()
  const shortId = Math.random().toString(36).substring(2, 6)
  const fileName = `${baseName}_${timestamp}_${shortId}.${extension}`
  if (cacheDir) {
    return `${cacheDir}/${fileName}`
  }
  return `/data/storage/el2/base/haps/entry/temp/${fileName}`
}


// ============================================================
// 6. multipart/form-data 构造器（修正版）
// ============================================================

/**
 * 构造 multipart/form-data body
 * @param fileData 文件二进制数据
 * @param fileName 文件名
 * @param fieldName 表单字段名（默认 file）
 * @param fields 额外表单字段（键值对，可选）
 * @returns { body: ArrayBuffer, boundary: string, contentType: string }
 */
interface GeneratedTypeLiteralInterface_1 {
  body: ArrayBuffer;
  boundary: string;
  contentType: string;
}

export function buildMultipartBody(
  fileData: ArrayBuffer,
  fileName: string,
  fieldName: string = 'file',
  fields?: Record<string, string | number>
): GeneratedTypeLiteralInterface_1 {
  const boundary: string = '----HarmonyBoundary' + Date.now().toString(16)
  const CRLF: string = '\r\n'
  const encoder: util.TextEncoder = new util.TextEncoder()

  const parts: Uint8Array[] = []

  // 1. 添加额外字段
  if (fields) {
    const fieldKeys: string[] = Object.keys(fields)
    for (const key of fieldKeys) {
      const value: string = String(fields[key])
      const fieldPart: string =
        '--' + boundary + CRLF +
          'Content-Disposition: form-data; name="' + key + '"' + CRLF +
          CRLF +
          value + CRLF
      parts.push(encoder.encode(fieldPart))
    }
  }

  // 2. 添加文件部分
  const fileHeader: string =
    '--' + boundary + CRLF +
      'Content-Disposition: form-data; name="' + fieldName + '"; filename="' + fileName + '"' + CRLF +
      'Content-Type: application/octet-stream' + CRLF +
      CRLF
  parts.push(encoder.encode(fileHeader))
  parts.push(new Uint8Array(fileData))
  parts.push(encoder.encode(CRLF))

  // 3. 结束边界
  const footer: string = '--' + boundary + '--' + CRLF
  parts.push(encoder.encode(footer))

  // 4. 合并
  let totalLength: number = 0
  for (const part of parts) {
    totalLength += part.length
  }

  const body: Uint8Array = new Uint8Array(totalLength)
  let offset: number = 0
  for (const part of parts) {
    body.set(part, offset)
    offset += part.length
  }

  return {
    body: body.buffer as ArrayBuffer,
    boundary: boundary,
    contentType: 'multipart/form-data; boundary=' + boundary
  }
}