import {
  Button,
  Descriptions,
  Drawer,
  Image,
  Popconfirm,
  Select,
  Space,
  Table,
  Tag,
  message,
} from "antd";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useMemo, useState } from "react";
import { useAuth } from "../auth/AuthContext";
import { approveStore, getStores, rejectStore } from "../api/seller";
import type { SellerStore } from "../api/types";

const statusOptions = [
  { label: "All", value: "All" },
  { label: "Pending", value: "Pending" },
  { label: "Approved", value: "Approved" },
  { label: "Rejected", value: "Rejected" },
];

function statusTag(status: number) {
  if (status === 0) return <Tag color="gold">Pending</Tag>;
  if (status === 1) return <Tag color="green">Approved</Tag>;
  if (status === 2) return <Tag color="red">Rejected</Tag>;
  return <Tag>Unknown</Tag>;
}

function businessTypeLabel(t: number) {
  if (t === 0) return "HomeFarmer";
  if (t === 1) return "HomeBaker";
  if (t === 2) return "DairySupplier";
  if (t === 3) return "GroceryReseller";
  return String(t);
}

export function SellersPage() {
  const { idToken } = useAuth();
  if (!idToken) throw new Error("Missing auth token");
  const qc = useQueryClient();

  const [status, setStatus] = useState<string>("All");
  const [selected, setSelected] = useState<SellerStore | null>(null);

  const storesQuery = useQuery({
    queryKey: ["stores", status],
    queryFn: () => getStores(idToken, status === "All" ? undefined : status),
  });

  const approveMutation = useMutation({
    mutationFn: (id: string) => approveStore(idToken, id),
    onSuccess: async () => {
      message.success("Store approved");
      await qc.invalidateQueries({ queryKey: ["stores"] });
    },
  });

  const rejectMutation = useMutation({
    mutationFn: (id: string) => rejectStore(idToken, id),
    onSuccess: async () => {
      message.success("Store rejected");
      await qc.invalidateQueries({ queryKey: ["stores"] });
    },
  });

  const data = useMemo(() => storesQuery.data ?? [], [storesQuery.data]);

  return (
    <div>
      <div
        style={{
          display: "flex",
          justifyContent: "space-between",
          alignItems: "center",
        }}
      >
        {/* <Typography.Title level={3} style={{ marginTop: 0 }}>
          Seller Stores
        </Typography.Title> */}
        <Select
          style={{ width: 200 }}
          value={status}
          onChange={setStatus}
          options={statusOptions}
        />
      </div>

      <Table<SellerStore>
        rowKey={(s) => s.id}
        loading={storesQuery.isLoading}
        dataSource={data}
        scroll={{ x: 1200 }}
        onRow={(s) => ({
          onClick: () => setSelected(s),
        })}
        columns={[
          { title: "Store", dataIndex: "storeName" },
          { title: "Owner", dataIndex: "ownerFullName" },
          {
            title: "Profile",
            render: (_, s) =>
              s.sellerProfileImageUrl ? (
                <Image
                  width={40}
                  height={40}
                  src={s.sellerProfileImageUrl}
                  alt="Seller"
                  style={{ borderRadius: 20, objectFit: "cover" }}
                />
              ) : (
                <Tag>None</Tag>
              ),
          },
          { title: "Email", dataIndex: "email" },
          { title: "Phone", dataIndex: "phoneNumber" },
          { title: "City", dataIndex: "city" },
          { title: "District", dataIndex: "district" },
          {
            title: "Business",
            dataIndex: "businessType",
            render: (v) => businessTypeLabel(v),
          },
          { title: "Status", dataIndex: "status", render: (v) => statusTag(v) },
          {
            title: "Created",
            dataIndex: "createdAt",
            render: (v) => new Date(v).toLocaleString(),
          },
          {
            title: "Actions",
            render: (_, s) => (
              <div style={{ display: "flex", gap: 8 }}>
                <Popconfirm
                  title="Approve this store?"
                  onConfirm={() => approveMutation.mutate(s.id)}
                  disabled={s.status === 1}
                >
                  <Button
                    disabled={s.status === 1}
                    loading={approveMutation.isPending}
                    onClick={(e) => {
                      e.stopPropagation();
                    }}
                  >
                    Approve
                  </Button>
                </Popconfirm>

                <Popconfirm
                  title="Reject this store?"
                  onConfirm={() => rejectMutation.mutate(s.id)}
                  disabled={s.status === 2}
                >
                  <Button
                    danger
                    disabled={s.status === 2}
                    loading={rejectMutation.isPending}
                    onClick={(e) => {
                      e.stopPropagation();
                    }}
                  >
                    Reject
                  </Button>
                </Popconfirm>
              </div>
            ),
          },
        ]}
      />

      <Drawer
        title="Seller store details"
        width={620}
        open={!!selected}
        onClose={() => setSelected(null)}
        extra={
          selected ? (
            <Space>
              <Popconfirm
                title="Approve this store?"
                onConfirm={() => approveMutation.mutate(selected.id)}
                disabled={selected.status === 1}
              >
                <Button
                  disabled={selected.status === 1}
                  loading={approveMutation.isPending}
                >
                  Approve
                </Button>
              </Popconfirm>
              <Popconfirm
                title="Reject this store?"
                onConfirm={() => rejectMutation.mutate(selected.id)}
                disabled={selected.status === 2}
              >
                <Button
                  danger
                  disabled={selected.status === 2}
                  loading={rejectMutation.isPending}
                >
                  Reject
                </Button>
              </Popconfirm>
            </Space>
          ) : null
        }
      >
        {selected ? (
          <Space direction="vertical" size={16} style={{ width: "100%" }}>
            <Descriptions bordered size="small" column={1}>
              <Descriptions.Item label="ID">{selected.id}</Descriptions.Item>
              <Descriptions.Item label="Status">
                {statusTag(selected.status)}
              </Descriptions.Item>
              <Descriptions.Item label="Store name">
                {selected.storeName}
              </Descriptions.Item>
              <Descriptions.Item label="Description">
                {selected.storeDescription}
              </Descriptions.Item>

              <Descriptions.Item label="Owner">
                {selected.ownerFullName}
              </Descriptions.Item>
              <Descriptions.Item label="Seller profile image URL">
                {selected.sellerProfileImageUrl ?? "-"}
              </Descriptions.Item>
              <Descriptions.Item label="Email">
                {selected.email}
              </Descriptions.Item>
              <Descriptions.Item label="Phone">
                {selected.phoneNumber}
              </Descriptions.Item>

              <Descriptions.Item label="Address">
                {selected.streetAddress}
              </Descriptions.Item>
              <Descriptions.Item label="City">
                {selected.city}
              </Descriptions.Item>
              <Descriptions.Item label="District">
                {selected.district}
              </Descriptions.Item>
              <Descriptions.Item label="Country">
                {selected.country}
              </Descriptions.Item>
              <Descriptions.Item label="Google maps pin">
                {selected.googleMapsPin ?? "-"}
              </Descriptions.Item>

              <Descriptions.Item label="Business type">
                {businessTypeLabel(selected.businessType)}
              </Descriptions.Item>
              <Descriptions.Item label="NIC">
                {selected.nicNumber ?? "-"}
              </Descriptions.Item>
              <Descriptions.Item label="Business registration">
                {selected.businessRegistration ?? "-"}
              </Descriptions.Item>
              <Descriptions.Item label="Food safety agreement">
                {selected.foodSafetyAgreementAccepted
                  ? "Accepted"
                  : "Not accepted"}
              </Descriptions.Item>

              <Descriptions.Item label="Created">
                {new Date(selected.createdAt).toLocaleString()}
              </Descriptions.Item>
              <Descriptions.Item label="Updated">
                {new Date(selected.updatedAt).toLocaleString()}
              </Descriptions.Item>
            </Descriptions>

            {(selected.storeLogoUrl || selected.storeBannerImageUrl) && (
              <Space wrap>
                {selected.sellerProfileImageUrl && (
                  <Image
                    width={120}
                    src={selected.sellerProfileImageUrl}
                    alt="Seller profile"
                  />
                )}
                {selected.storeLogoUrl && (
                  <Image
                    width={120}
                    src={selected.storeLogoUrl}
                    alt="Store logo"
                  />
                )}
                {selected.storeBannerImageUrl && (
                  <Image
                    width={240}
                    src={selected.storeBannerImageUrl}
                    alt="Store banner"
                  />
                )}
              </Space>
            )}
          </Space>
        ) : null}
      </Drawer>
    </div>
  );
}
