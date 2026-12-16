-- +goose Up
-- Phase 2, nhắc việc (Task/Reminder): "Công việc sắp tới" trên Tổng quan và "Nhắc nhở hôm nay" ở danh sách vườn.
-- Đồng bộ như các bản ghi canh tác khác (ADR-016): UUID do client sinh, version tăng mỗi lần ghi.

CREATE TABLE farm_tasks (
    id                 UUID PRIMARY KEY,
    farm_id            UUID NOT NULL REFERENCES farms(id),
    orchard_id         UUID REFERENCES orchards(id),   -- null = việc chung cả trang trại
    title              TEXT NOT NULL,
    activity_type_code TEXT,                          -- loại hoạt động để mở đúng form khi "Ghi nhận"
    due_on             DATE NOT NULL,
    due_time           TIME,
    repeat_days        INT CHECK (repeat_days BETWEEN 1 AND 365), -- làm xong thì tạo việc mới sau N ngày
    assignee_id        UUID REFERENCES users(id),
    notes              TEXT,
    status             TEXT NOT NULL DEFAULT 'OPEN' CHECK (status IN ('OPEN','DONE','CANCELLED')),
    done_at            TIMESTAMPTZ,
    done_by            UUID REFERENCES users(id),
    activity_id        UUID REFERENCES farm_activities(id), -- hoạt động đã ghi nhận cho việc này
    next_task_id       UUID,                                -- việc lặp lại được tạo khi hoàn thành
    created_by         UUID REFERENCES users(id),
    version            BIGINT NOT NULL DEFAULT 0,
    created_at         TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at         TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at         TIMESTAMPTZ
);
CREATE INDEX farm_tasks_due_idx ON farm_tasks(farm_id, status, due_on);
CREATE INDEX farm_tasks_version_idx ON farm_tasks(version);
CREATE TRIGGER farm_tasks_touch BEFORE INSERT OR UPDATE ON farm_tasks
    FOR EACH ROW EXECUTE FUNCTION touch_sync_row();

-- +goose Down
DROP TABLE farm_tasks;
