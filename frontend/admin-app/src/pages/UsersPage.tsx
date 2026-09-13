import {
  Button,
  Descriptions,
  Drawer,
  Image,
  Popconfirm,
  Space,
  Table,
  Tag,
  message,
} from "antd";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useMemo, useState } from "react";
import { useAuth } from "../auth/AuthContext";
import { activateUser, getAllUsers, suspendUser } from "../api/admin";
import type { ApiUser } from "../api/types";

function formatUserMode(mode: number) {
  if (mode === 0) return "Buyer";
  if (mode === 1) return "Seller";
  return String(mode);
}

export function UsersPage() {
  const { idToken } = useAuth();
  if (!idToken) throw new Error("Missing auth token");
  const qc = useQueryClient();

  const [selected, setSelected] = useState<ApiUser | null>(null);

  const usersQuery = useQuery({
    queryKey: ["users"],
    queryFn: () => getAllUsers(idToken),
  });

  const suspendMutation = useMutation({
    mutationFn: (id: string) => suspendUser(idToken, id),
    onSuccess: async () => {
      message.success("User suspended");
      await qc.invalidateQueries({ queryKey: ["users"] });
    },
  });

  const activateMutation = useMutation({
    mutationFn: (id: string) => activateUser(idToken, id),
    onSuccess: async () => {
      message.success("User activated");
      await qc.invalidateQueries({ queryKey: ["users"] });
    },
  });

  const data = useMemo(() => usersQuery.data ?? [], [usersQuery.data]);

  return (
    <div>
      {/* <Typography.Title level={3} style={{ marginTop: 0 }}>
        Users
      </Typography.Title> */}
      <Table<ApiUser>
        rowKey={(u) => u.id}
        loading={usersQuery.isLoading}
        dataSource={data}
        onRow={(u) => ({
          onClick: () => setSelected(u),
        })}
        columns={[
          { title: "Name", dataIndex: "name" },
          { title: "Email", dataIndex: "email" },
          { title: "Phone", dataIndex: "phone" },
          { title: "City", dataIndex: "city" },
          {
            title: "Profile",
            dataIndex: "profileCompleted",
            render: (v) =>
              v ? <Tag color="green">Complete</Tag> : <Tag>Pending</Tag>,
          },
          {
            title: "Status",
            render: (_, u) =>
              u.isSuspended ? (
                <Tag color="red">Suspended</Tag>
              ) : (
                <Tag color="green">Active</Tag>
              ),
          },
          {
            title: "Created",
            dataIndex: "createdAt",
            render: (v) => new Date(v).toLocaleString(),
          },
          {
            title: "Actions",
            render: (_, u) => {
              if (u.isSuspended) {
                return (
                  <Button
                    onClick={(e) => {
                      e.stopPropagation();
                      activateMutation.mutate(u.id);
                    }}
                    loading={activateMutation.isPending}
                  >
                    Activate
                  </Button>
                );
              }

              return (
                <Popconfirm
                  title="Suspend this user?"
                  onConfirm={() => suspendMutation.mutate(u.id)}
                >
                  <Button
                    danger
                    loading={suspendMutation.isPending}
                    onClick={(e) => {
                      e.stopPropagation();
                    }}
                  >
                    Suspend
                  </Button>
                </Popconfirm>
              );
            },
          },
        ]}
      />

      <Drawer
        title="User details"
        width={520}
        open={!!selected}
        onClose={() => setSelected(null)}
        extra={
          selected ? (
            <Space>
              {selected.isSuspended ? (
                <Button
                  onClick={() => activateMutation.mutate(selected.id)}
                  loading={activateMutation.isPending}
                >
                  Activate
                </Button>
              ) : (
                <Popconfirm
                  title="Suspend this user?"
                  onConfirm={() => suspendMutation.mutate(selected.id)}
                >
                  <Button danger loading={suspendMutation.isPending}>
                    Suspend
                  </Button>
                </Popconfirm>
              )}
            </Space>
          ) : null
        }
      >
        {selected ? (
          <Space direction="vertical" size={16} style={{ width: "100%" }}>
            {selected.profileImageUrl ? (
              <Image width={120} src={selected.profileImageUrl} alt="Profile" />
            ) : null}
            <Descriptions bordered size="small" column={1}>
              <Descriptions.Item label="ID">{selected.id}</Descriptions.Item>
              <Descriptions.Item label="Firebase UID">
                {selected.firebaseUid}
              </Descriptions.Item>
              <Descriptions.Item label="Name">
                {selected.name}
              </Descriptions.Item>
              <Descriptions.Item label="Email">
                {selected.email}
              </Descriptions.Item>
              <Descriptions.Item label="Phone">
                {selected.phone}
              </Descriptions.Item>
              <Descriptions.Item label="Address">
                {selected.addressLine1}
              </Descriptions.Item>
              <Descriptions.Item label="City">
                {selected.city}
              </Descriptions.Item>
              <Descriptions.Item label="Postal code">
                {selected.postalCode}
              </Descriptions.Item>
              <Descriptions.Item label="Country">
                {selected.country}
              </Descriptions.Item>
              <Descriptions.Item label="Profile image URL">
                {selected.profileImageUrl ?? "-"}
              </Descriptions.Item>
              <Descriptions.Item label="Profile completed">
                {selected.profileCompleted ? "Yes" : "No"}
              </Descriptions.Item>
              <Descriptions.Item label="Last active mode">
                {formatUserMode(selected.lastActiveMode)}
              </Descriptions.Item>
              <Descriptions.Item label="Suspended">
                {selected.isSuspended ? "Yes" : "No"}
              </Descriptions.Item>
              <Descriptions.Item label="Created">
                {new Date(selected.createdAt).toLocaleString()}
              </Descriptions.Item>
            </Descriptions>
          </Space>
        ) : null}
      </Drawer>
    </div>
  );
}
