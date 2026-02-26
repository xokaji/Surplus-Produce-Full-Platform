import {
  Button,
  Form,
  Input,
  InputNumber,
  Modal,
  Popconfirm,
  Select,
  Switch,
  Table,
  Typography,
  message,
} from 'antd'
import { useMemo, useState } from 'react'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { useAuth } from '../auth/AuthContext'
import { deleteProduce, getAllProduce, updateProduce } from '../api/produce'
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
  const [form] = Form.useForm<UpdateProduceRequest & { galleryCsv?: string }>()

  const data = useMemo(() => produceQuery.data ?? [], [produceQuery.data])

  return (
    <div>
      <Typography.Title level={3} style={{ marginTop: 0 }}>
        Produce
      </Typography.Title>

      <Table<Produce>
        rowKey={(p) => p.id}
        loading={produceQuery.isLoading}
        dataSource={data}
        columns={[
          { title: 'Title', dataIndex: 'title' },
          { title: 'Price', dataIndex: 'price' },
          { title: 'Stock', dataIndex: 'stockQuantity' },
          {
            title: 'Visibility',
            dataIndex: 'visibilityStatus',
            render: (v) => visibilityOptions.find((x) => x.value === v)?.label ?? v,
          },
          {
            title: 'Expiry',
            dataIndex: 'expiryDate',
            render: (v) => new Date(v).toLocaleDateString(),
          },
          {
            title: 'Actions',
            render: (_, p) => (
              <div style={{ display: 'flex', gap: 8 }}>
                <Button
                  onClick={() => {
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
                  }}
                >
                  Edit
                </Button>
                <Popconfirm
                  title="Delete this produce?"
                  onConfirm={() => deleteMutation.mutate(p.id)}
                >
                  <Button danger loading={deleteMutation.isPending}>
                    Delete
                  </Button>
                </Popconfirm>
              </div>
            ),
          },
        ]}
      />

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
