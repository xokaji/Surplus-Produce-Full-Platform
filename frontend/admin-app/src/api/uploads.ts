import { apiClient } from './client'

export type UploadPurpose =
  | 'product'
  | 'sellerLogo'
  | 'sellerBanner'
  | 'buyerProfile'
  | 'shopBanner'

type UploadImageResponse = {
  url: string
  relativePath: string
  purpose: string
  sizeBytes: number
}

export type UploadedImage = {
  url: string
  relativePath: string
}

export async function uploadImage(
  idToken: string,
  file: File,
  purpose: UploadPurpose,
): Promise<string> {
  const uploaded = await uploadImageDetailed(idToken, file, purpose)
  return uploaded.url
}

export async function uploadImageDetailed(
  idToken: string,
  file: File,
  purpose: UploadPurpose,
): Promise<UploadedImage> {
  const form = new FormData()
  form.append('file', file)
  form.append('purpose', purpose)

  const res = await apiClient(idToken).post<UploadImageResponse>('/uploads/images', form)
  return {
    url: res.data.url,
    relativePath: res.data.relativePath,
  }
}
