import {
  Button,
  Form,
  Image,
  Input,
  InputNumber,
  Modal,
  Popconfirm,
  Space,
  Switch,
  Table,
  Typography,
  message,
} from 'antd'
import { useMemo, useState } from 'react'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { useAuth } from '../auth/AuthContext'
import { env } from '../auth/env'
import {
  createShopBanner,
  deleteShopBanner,
  getShopBanners,
  updateShopBanner,
} from '../api/admin'
import { uploadImageDetailed } from '../api/uploads'
import type { ShopBanner, UpsertShopBannerRequest } from '../api/types'

export function ShopBannersPage() {
  const { idToken } = useAuth()
  const qc = useQueryClient()

  const bannersQuery = useQuery({
    queryKey: ['shop-banners'],
    enabled: !!idToken,
    queryFn: () => getShopBanners(idToken as string),
  })

  const createMutation = useMutation({
    mutationFn: (req: UpsertShopBannerRequest) => {
      if (!idToken) throw new Error('Please sign in again.')
      return createShopBanner(idToken, req)
    },
    onSuccess: async () => {
      message.success('Banner created')
      await qc.invalidateQueries({ queryKey: ['shop-banners'] })
    },
    onError: (error) => {
      const msg = error instanceof Error ? error.message : 'Failed to create banner'
      message.error(msg)
    },
  })

  const updateMutation = useMutation({
    mutationFn: ({ id, req }: { id: string; req: UpsertShopBannerRequest }) =>
      !idToken ? Promise.reject(new Error('Please sign in again.')) : updateShopBanner(idToken, id, req),
    onSuccess: async () => {
      message.success('Banner updated')
      await qc.invalidateQueries({ queryKey: ['shop-banners'] })
    },
    onError: (error) => {
      const msg = error instanceof Error ? error.message : 'Failed to update banner'
      message.error(msg)
    },
  })

  const deleteMutation = useMutation({
    mutationFn: (id: string) => {
      if (!idToken) throw new Error('Please sign in again.')
      return deleteShopBanner(idToken, id)
    },
    onSuccess: async () => {
      message.success('Banner deleted')
      await qc.invalidateQueries({ queryKey: ['shop-banners'] })
    },
    onError: (error) => {
      const msg = error instanceof Error ? error.message : 'Failed to delete banner'
      message.error(msg)
    },
  })

  const [editing, setEditing] = useState<ShopBanner | null>(null)
  const [creating, setCreating] = useState(false)
  const [uploading, setUploading] = useState(false)
  const [form] = Form.useForm<UpsertShopBannerRequest>()

  const data = useMemo(() => bannersQuery.data ?? [], [bannersQuery.data])

  const openCreate = () => {
    setEditing(null)
    setCreating(true)
    form.setFieldsValue({
      title: '',
      subtitle: '',
      imageUrl: '',
      sortOrder: 0,
      isActive: true,
    })
  }

  const openEdit = (banner: ShopBanner) => {
    setCreating(false)
    setEditing(banner)
    form.setFieldsValue({
      title: banner.title,
      subtitle: banner.subtitle,
      imageUrl: banner.imageUrl,
      sortOrder: banner.sortOrder,
      isActive: banner.isActive,
    })
  }

  const onPickImage = async (file?: File) => {
    if (!file) return
    if (!idToken) {
      message.error('Please sign in again.')
      return
    }
    setUploading(true)
    try {
      const uploaded = await uploadImageDetailed(idToken, file, 'shopBanner')
      // Save relative path so other devices can resolve with their own API host.
      form.setFieldValue('imageUrl', uploaded.relativePath || uploaded.url)
      message.success('Banner image uploaded')
    } catch (error) {
      const msg = error instanceof Error ? error.message : 'Image upload failed'
      message.error(msg)
    } finally {
      setUploading(false)
    }
  }

  const resolveImageUrl = (raw: string) => {
    const value = (raw ?? '').trim()
    if (!value) return ''
    if (value.startsWith('http://') || value.startsWith('https://')) return value
    try {
      const base = new URL(env.apiBaseUrl)
      return `${base.protocol}//${base.host}${value.startsWith('/') ? value : `/${value}`}`
    } catch (_) {
      return value
    }
  }

  return (
    <div>
      {!idToken && (
        <Typography.Text type="danger">
          Session expired. Please sign in again.
        </Typography.Text>
      )}
      <Space
        style={{
          width: '100%',
          justifyContent: 'space-between',
          marginBottom: 12,
        }}
      >
        {/* <Typography.Title level={3} style={{ margin: 0 }}>
         Shop Banners 
        </Typography.Title> */}
        <Button type="primary" onClick={openCreate}>
          Add Banner
        </Button>
      </Space>

      <Table<ShopBanner>
        rowKey={(b) => b.id}
        loading={bannersQuery.isLoading}
        dataSource={data}
        pagination={{ pageSize: 8 }}
        columns={[
          {
            title: 'Preview',
            dataIndex: 'imageUrl',
            render: (url: string) =>
              url ? (
                <Image
                  src={resolveImageUrl(url)}
                  width={120}
                  height={56}
                  style={{ objectFit: 'cover' }}
                />
              ) : '-',
          },
          { title: 'Title', dataIndex: 'title' },
          { title: 'Subtitle', dataIndex: 'subtitle' },
          { title: 'Sort', dataIndex: 'sortOrder' },
          {
            title: 'Active',
            dataIndex: 'isActive',
            render: (active: boolean) => (active ? 'Yes' : 'No'),
          },
          {
            title: 'Actions',
            render: (_, row) => (
              <Space>
                <Button onClick={() => openEdit(row)}>Edit</Button>
                <Popconfirm
                  title="Delete this banner?"
                  onConfirm={() => deleteMutation.mutate(row.id)}
                >
                  <Button danger loading={deleteMutation.isPending}>
                    Delete
                  </Button>
                </Popconfirm>
              </Space>
            ),
          },
        ]}
      />

      <Modal
        title={creating ? 'Add Shop Banner' : 'Edit Shop Banner'}
        open={creating || !!editing}
        onCancel={() => {
          setCreating(false)
          setEditing(null)
        }}
        okText={creating ? 'Create' : 'Save'}
        confirmLoading={createMutation.isPending || updateMutation.isPending}
        onOk={async () => {
          try {
            const values = await form.validateFields()
            if (creating) {
              await createMutation.mutateAsync(values)
            } else if (editing) {
              await updateMutation.mutateAsync({ id: editing.id, req: values })
            }
            setCreating(false)
            setEditing(null)
          } catch (_) {
            // Errors are surfaced via mutation onError/message; keep modal open.
          }
        }}
      >
        <Form form={form} layout="vertical">
          <Form.Item name="title" label="Title" rules={[{ required: true }]}>
            <Input maxLength={120} />
          </Form.Item>
          <Form.Item name="subtitle" label="Subtitle" rules={[{ required: true }]}>
            <Input maxLength={220} />
          </Form.Item>
          <Form.Item
            name="imageUrl"
            label="Image URL"
            rules={[{ required: true, message: 'Banner image is required' }]}
          >
            <Input />
          </Form.Item>
          <Form.Item label="Upload Image">
            <Input
              type="file"
              accept="image/png,image/jpeg,image/webp"
              disabled={uploading}
              onChange={(e) => {
                const file = e.target.files?.[0]
                void onPickImage(file)
                e.currentTarget.value = ''
              }}
            />
          </Form.Item>
          <Form.Item name="sortOrder" label="Sort Order" rules={[{ required: true }]}>
            <InputNumber min={0} style={{ width: '100%' }} />
          </Form.Item>
          <Form.Item name="isActive" label="Active" valuePropName="checked">
            <Switch />
          </Form.Item>
        </Form>
      </Modal>
    </div>
  )
}
