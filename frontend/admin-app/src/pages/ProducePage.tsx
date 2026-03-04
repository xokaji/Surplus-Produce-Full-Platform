import {
  Button,
  Descriptions,
  Drawer,
  Form,
  Image,
  Input,
  InputNumber,
  Modal,
  Popconfirm,
  Select,
  Space,
  Switch,
  Table,
  Tag,
  Typography,
  message,
} from 'antd'
import { useMemo, useState } from 'react'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { useAuth } from '../auth/AuthContext'
import { deleteProduce, getAllProduce, updateProduce } from '../api/produce'
import { uploadImage } from '../api/uploads'
import type {
  Produce,
  ProduceCategory,
  ProduceVisibilityStatus,
  UnitType,
  UpdateProduceRequest,
} from '../api/types'

const categoryOptions: { label: string; value: ProduceCategory }[] = [
  { label: 'Vegetables', value: 0 },
  { label: 'Fruits', value: 1 },
  { label: 'Dairy', value: 2 },
  { label: 'Bakery', value: 3 },
]

const unitOptions: { label: string; value: UnitType }[] = [
  { label: 'Kg', value: 0 },
  { label: 'G', value: 1 },
  { label: 'Litre', value: 2 },
  { label: 'Ml', value: 3 },
  { label: 'Piece', value: 4 },
  { label: 'Pack', value: 5 },
]

const visibilityOptions: { label: string; value: ProduceVisibilityStatus }[] = [
  { label: 'Draft', value: 0 },
  { label: 'Published', value: 1 },
  { label: 'OutOfStock', value: 2 },
  { label: 'Unpublished', value: 3 },
]

export function ProducePage() {
  const { idToken } = useAuth()
  if (!idToken) throw new Error('Missing auth token')
  const qc = useQueryClient()

  const produceQuery = useQuery({
    queryKey: ['produce'],
    queryFn: () => getAllProduce(idToken),
  })

  const deleteMutation = useMutation({
    mutationFn: (id: string) => deleteProduce(idToken, id),
    onSuccess: async () => {
      message.success('Produce deleted')
      await qc.invalidateQueries({ queryKey: ['produce'] })
    },
  })

  const updateMutation = useMutation({
    mutationFn: ({ id, req }: { id: string; req: UpdateProduceRequest }) =>
      updateProduce(idToken, id, req),
    onSuccess: async () => {
      message.success('Produce updated')
      await qc.invalidateQueries({ queryKey: ['produce'] })
    },
  })

  const [editing, setEditing] = useState<Produce | null>(null)
  const [selected, setSelected] = useState<Produce | null>(null)
  const [uploadingMainImage, setUploadingMainImage] = useState(false)
  const [form] = Form.useForm<UpdateProduceRequest & { galleryCsv?: string }>()

  const data = useMemo(() => produceQuery.data ?? [], [produceQuery.data])

  const openEdit = (p: Produce) => {
    setEditing(p)
    form.setFieldsValue({
      title: p.title,
      description: p.description,
      category: p.category,
      subType: p.subType ?? undefined,
      price: p.price,
      unit: p.unit,
      stockQuantity: p.stockQuantity,
      expiryDate: p.expiryDate,
      harvestDate: p.harvestDate ?? undefined,
      isOrganic: p.isOrganic,
      mainImageUrl: p.mainImageUrl,
      visibilityStatus: p.visibilityStatus,
      galleryCsv: (p.galleryImageUrls ?? []).join(', '),
    })
  }

  const onPickMainImage = async (file?: File) => {
    if (!file || !editing) return
    setUploadingMainImage(true)
    try {
      const url = await uploadImage(idToken, file, 'product')
      form.setFieldValue('mainImageUrl', url)
      message.success('Main image uploaded')
    } catch (error) {
      const msg =
        error instanceof Error ? error.message : 'Failed to upload main image'
      message.error(msg)
    } finally {
      setUploadingMainImage(false)
    }
  }

  return (
    <div>
      <Typography.Title level={3} style={{ marginTop: 0 }}>
        Produce
      </Typography.Title>

      <Table<Produce>
        rowKey={(p) => p.id}
        loading={produceQuery.isLoading}
        dataSource={data}
        scroll={{ x: 1400 }}
        onRow={(p) => ({
          onClick: () => setSelected(p),
        })}
        columns={[
          { title: 'Title', dataIndex: 'title' },
          {
            title: 'Store',
            dataIndex: 'sellerStoreId',
            render: (v: string) => (v.length > 10 ? `${v.slice(0, 8)}…` : v),
          },
          { title: 'Price', dataIndex: 'price' },
          {
            title: 'Category',
            dataIndex: 'category',
            render: (v) => categoryOptions.find((x) => x.value === v)?.label ?? v,
          },
          {
            title: 'Unit',
            dataIndex: 'unit',
            render: (v) => unitOptions.find((x) => x.value === v)?.label ?? v,
          },
          { title: 'Stock', dataIndex: 'stockQuantity' },
          {
            title: 'Organic',
            dataIndex: 'isOrganic',
            render: (v) => (v ? <Tag color="green">Yes</Tag> : <Tag>No</Tag>),
          },
          {
            title: 'Visibility',
            dataIndex: 'visibilityStatus',
            render: (v) => visibilityOptions.find((x) => x.value === v)?.label ?? v,
          },
          {
            title: 'Rating',
            render: (_, p) => `${Number(p.averageRating ?? 0).toFixed(1)} (${p.reviewCount ?? 0})`,
          },
          {
            title: 'Expiry',
            dataIndex: 'expiryDate',
            render: (v) => new Date(v).toLocaleDateString(),
          },
          {
            title: 'Created',
            dataIndex: 'createdAt',
            render: (v) => new Date(v).toLocaleString(),
          },
          {
            title: 'Actions',
            render: (_, p) => (
              <div style={{ display: 'flex', gap: 8 }}>
                <Button
                  onClick={(e) => {
                    e.stopPropagation()
                    openEdit(p)
                  }}
                >
                  Edit
                </Button>
                <Popconfirm
                  title="Delete this produce?"
                  onConfirm={() => deleteMutation.mutate(p.id)}
                >
                  <Button
                    danger
                    loading={deleteMutation.isPending}
                    onClick={(e) => {
                      e.stopPropagation()
                    }}
                  >
                    Delete
                  </Button>
                </Popconfirm>
              </div>
            ),
          },
        ]}
      />

      <Drawer
        title="Produce details"
        width={720}
        open={!!selected}
        onClose={() => setSelected(null)}
        extra={
          selected ? (
            <Space>
              <Button onClick={() => openEdit(selected)}>Edit</Button>
              <Popconfirm
                title="Delete this produce?"
                onConfirm={() => deleteMutation.mutate(selected.id)}
              >
                <Button danger loading={deleteMutation.isPending}>
                  Delete
                </Button>
              </Popconfirm>
            </Space>
          ) : null
        }
      >
        {selected ? (
          <Space direction="vertical" size={16} style={{ width: '100%' }}>
            <Descriptions bordered size="small" column={1}>
              <Descriptions.Item label="ID">{selected.id}</Descriptions.Item>
              <Descriptions.Item label="Seller store ID">
                {selected.sellerStoreId}
              </Descriptions.Item>
              <Descriptions.Item label="Title">{selected.title}</Descriptions.Item>
              <Descriptions.Item label="Description">
                {selected.description}
              </Descriptions.Item>
              <Descriptions.Item label="Category">
                {categoryOptions.find((x) => x.value === selected.category)?.label ??
                  selected.category}
              </Descriptions.Item>
              <Descriptions.Item label="Sub-type">
                {selected.subType ?? '-'}
              </Descriptions.Item>
              <Descriptions.Item label="Price">{selected.price}</Descriptions.Item>
              <Descriptions.Item label="Unit">
                {unitOptions.find((x) => x.value === selected.unit)?.label ??
                  selected.unit}
              </Descriptions.Item>
              <Descriptions.Item label="Stock quantity">
                {selected.stockQuantity}
              </Descriptions.Item>
              <Descriptions.Item label="Organic">
                {selected.isOrganic ? 'Yes' : 'No'}
              </Descriptions.Item>
              <Descriptions.Item label="Visibility">
                {visibilityOptions.find((x) => x.value === selected.visibilityStatus)
                  ?.label ?? selected.visibilityStatus}
              </Descriptions.Item>
              <Descriptions.Item label="Expiry">
                {new Date(selected.expiryDate).toLocaleString()}
              </Descriptions.Item>
              <Descriptions.Item label="Harvest">
                {selected.harvestDate
                  ? new Date(selected.harvestDate).toLocaleString()
                  : '-'}
              </Descriptions.Item>
              <Descriptions.Item label="Rating">
                {Number(selected.averageRating ?? 0).toFixed(1)} ({selected.reviewCount ?? 0}
                )
              </Descriptions.Item>
              <Descriptions.Item label="Created">
                {new Date(selected.createdAt).toLocaleString()}
              </Descriptions.Item>
            </Descriptions>

            <Space wrap>
              {selected.mainImageUrl && (
                <Image width={240} src={selected.mainImageUrl} alt="Main" />
              )}
              {(selected.galleryImageUrls ?? []).map((url) => (
                <Image key={url} width={120} src={url} alt="Gallery" />
              ))}
            </Space>
          </Space>
        ) : null}
      </Drawer>

      <Modal
        title="Edit produce"
        open={!!editing}
        onCancel={() => setEditing(null)}
        okText="Save"
        confirmLoading={updateMutation.isPending}
        onOk={async () => {
          const values = await form.validateFields()
          if (!editing) return
          const req: UpdateProduceRequest = {
            title: values.title,
            description: values.description,
            category: values.category,
            subType: values.subType,
            price: values.price,
            unit: values.unit,
            stockQuantity: values.stockQuantity,
            expiryDate: values.expiryDate,
            harvestDate: values.harvestDate,
            isOrganic: values.isOrganic,
            mainImageUrl: values.mainImageUrl,
            galleryImageUrls: values.galleryCsv
              ? values.galleryCsv
                  .split(',')
                  .map((s) => s.trim())
                  .filter(Boolean)
              : [],
            visibilityStatus: values.visibilityStatus,
          }
          updateMutation.mutate({ id: editing.id, req })
          setEditing(null)
        }}
      >
        <Form form={form} layout="vertical">
          <Form.Item name="title" label="Title" rules={[{ required: true }]}>
            <Input />
          </Form.Item>
          <Form.Item
            name="description"
            label="Description"
            rules={[{ required: true }]}
          >
            <Input.TextArea rows={3} />
          </Form.Item>

          <Form.Item name="category" label="Category" rules={[{ required: true }]}>
            <Select options={categoryOptions} />
          </Form.Item>
          <Form.Item name="subType" label="Sub-type">
            <Input />
          </Form.Item>

          <Form.Item name="price" label="Price" rules={[{ required: true }]}>
            <InputNumber style={{ width: '100%' }} min={0} step={0.01} />
          </Form.Item>
          <Form.Item name="unit" label="Unit" rules={[{ required: true }]}>
            <Select options={unitOptions} />
          </Form.Item>
          <Form.Item
            name="stockQuantity"
            label="Stock quantity"
            rules={[{ required: true }]}
          >
            <InputNumber style={{ width: '100%' }} min={0} step={0.1} />
          </Form.Item>

          <Form.Item
            name="expiryDate"
            label="Expiry date (ISO string)"
            rules={[{ required: true }]}
          >
            <Input placeholder="2026-02-26T00:00:00Z" />
          </Form.Item>
          <Form.Item name="harvestDate" label="Harvest date (ISO string)">
            <Input placeholder="2026-02-20T00:00:00Z" />
          </Form.Item>

          <Form.Item name="isOrganic" label="Organic" valuePropName="checked">
            <Switch />
          </Form.Item>

          <Form.Item
            name="mainImageUrl"
            label="Main image URL"
            rules={[{ required: true }]}
          >
            <Input />
          </Form.Item>
          <Form.Item label="Upload main image">
            <input
              type="file"
              accept=".jpg,.jpeg,.png,.webp,image/jpeg,image/png,image/webp"
              onChange={(e) => {
                const next = e.target.files?.[0]
                void onPickMainImage(next)
                e.currentTarget.value = ''
              }}
              disabled={uploadingMainImage}
            />
            {uploadingMainImage ? (
              <Typography.Text type="secondary" style={{ marginLeft: 8 }}>
                Uploading...
              </Typography.Text>
            ) : null}
          </Form.Item>
          <Form.Item
            name="galleryCsv"
            label="Gallery image URLs (comma-separated)"
          >
            <Input />
          </Form.Item>

          <Form.Item
            name="visibilityStatus"
            label="Visibility"
            rules={[{ required: true }]}
          >
            <Select options={visibilityOptions} />
          </Form.Item>
        </Form>
      </Modal>
    </div>
  )
}
