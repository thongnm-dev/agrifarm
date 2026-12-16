// Package ledger là sổ công nợ (Phase 2): phải thu theo người mua (phiếu bán đã xác nhận chưa thu đủ)
// và phải trả theo nhà cung cấp (phiếu nhập mua chịu chưa trả đủ). Không có bảng riêng:
// số dư luôn tính từ chứng từ và các lần thanh toán, nên không lệch với phiếu bán/phiếu nhập.
package ledger

import (
	"context"
	"errors"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/shopspring/decimal"

	"github.com/thongnm-dev/agrifarm/backend/internal/platform/database"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/dbutil"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

type Side string

const (
	Receivables Side = "receivables"
	Payables    Side = "payables"
)

// NoParty là mã nhóm cho phiếu bán không ghi người mua.
const NoParty = "none"

var ErrOverpaid = httpx.NewError(422, "OVERPAID", "Số tiền vượt quá tổng còn nợ")

type Service struct {
	db  *pgxpool.Pool
	now func() time.Time
}

func NewService(db *pgxpool.Pool, now func() time.Time) *Service {
	if now == nil {
		now = time.Now
	}
	return &Service{db: db, now: now}
}

type PartyBalance struct {
	PartyID        *uuid.UUID      `json:"party_id"`
	PartyName      string          `json:"party_name"`
	Phone          *string         `json:"phone"`
	TotalVND       decimal.Decimal `json:"total_vnd"`
	PaidVND        decimal.Decimal `json:"paid_vnd"`
	OutstandingVND decimal.Decimal `json:"outstanding_vnd"`
	OverdueVND     decimal.Decimal `json:"overdue_vnd"`
	OpenCount      int             `json:"open_count"`
	OldestOpenOn   *string         `json:"oldest_open_on"`
	NextDueOn      *string         `json:"next_due_on"`
}

type Summary struct {
	Side           Side            `json:"side"`
	OutstandingVND decimal.Decimal `json:"outstanding_vnd"`
	OverdueVND     decimal.Decimal `json:"overdue_vnd"`
	Items          []PartyBalance  `json:"items"`
}

type Document struct {
	ID             uuid.UUID       `json:"id"`
	Date           string          `json:"date"`
	DueOn          *string         `json:"due_on"`
	Title          string          `json:"title"`
	TotalVND       decimal.Decimal `json:"total_vnd"`
	PaidVND        decimal.Decimal `json:"paid_vnd"`
	OutstandingVND decimal.Decimal `json:"outstanding_vnd"`
	Overdue        bool            `json:"overdue"`
}

type Payment struct {
	ID         uuid.UUID       `json:"id"`
	DocumentID uuid.UUID       `json:"document_id"`
	PaidOn     string          `json:"paid_on"`
	AmountVND  decimal.Decimal `json:"amount_vnd"`
	Method     *string         `json:"method"`
	Notes      *string         `json:"notes"`
}

type Detail struct {
	Side      Side         `json:"side"`
	Party     PartyBalance `json:"party"`
	Documents []Document   `json:"documents"`
	Payments  []Payment    `json:"payments"`
}

// docsSQL trả mọi chứng từ đã xác nhận của một phía: party_id, id, ngày, hạn trả, tiêu đề, tổng, đã trả.
func docsSQL(side Side) string {
	if side == Payables {
		return `SELECT p.supplier_id AS party_id, p.id, p.purchased_on AS on_date, p.due_on, p.farm_id,
			COALESCE(p.notes, 'Phiếu nhập vật tư') AS title, p.total_vnd AS total,
			COALESCE((SELECT sum(amount_vnd) FROM supplier_payments sp WHERE sp.purchase_id=p.id AND sp.deleted_at IS NULL), 0) AS paid,
			p.created_at
		FROM purchases p
		WHERE p.status='CONFIRMED' AND p.on_credit AND p.deleted_at IS NULL`
	}
	return `SELECT COALESCE(b.merged_into_id, s.buyer_id) AS party_id, s.id, s.sold_on AS on_date, NULL::date AS due_on, s.farm_id,
			CASE WHEN s.sale_type='LUMP_SUM' THEN 'Bán sầu riêng (bao vườn)' ELSE 'Bán sầu riêng' END AS title, s.total_vnd AS total,
			COALESCE((SELECT sum(amount_vnd) FROM payments pm WHERE pm.sale_id=s.id AND pm.deleted_at IS NULL), 0) AS paid,
			s.created_at
		FROM sales s LEFT JOIN buyers b ON b.id=s.buyer_id
		WHERE s.status='CONFIRMED' AND s.deleted_at IS NULL`
}

func partyTable(side Side) string {
	if side == Payables {
		return "suppliers"
	}
	return "buyers"
}

func (s *Service) today() string { return dbutil.Today(s.now()) }

const balanceCols = `COALESCE(sum(d.total), 0), COALESCE(sum(d.paid), 0), COALESCE(sum(GREATEST(d.total - d.paid, 0)), 0),
	COALESCE(sum(GREATEST(d.total - d.paid, 0)) FILTER (WHERE d.due_on < $2::date), 0),
	count(*) FILTER (WHERE d.total > d.paid), (min(d.on_date) FILTER (WHERE d.total > d.paid))::text,
	(min(d.due_on) FILTER (WHERE d.total > d.paid))::text`

func scanBalance(r pgx.Row, b *PartyBalance) error {
	var name *string
	if err := r.Scan(&b.PartyID, &name, &b.Phone, &b.TotalVND, &b.PaidVND, &b.OutstandingVND, &b.OverdueVND, &b.OpenCount,
		&b.OldestOpenOn, &b.NextDueOn); err != nil {
		return err
	}
	b.PartyName = partyName(b.PartyID, name)
	return nil
}

func partyName(id *uuid.UUID, name *string) string {
	if id == nil || name == nil {
		return "Chưa ghi tên"
	}
	return *name
}

// Summary liệt kê các đối tác còn nợ, nợ nhiều trước.
func (s *Service) Summary(ctx context.Context, farmID uuid.UUID, side Side) (*Summary, error) {
	rows, err := s.db.Query(ctx, `SELECT d.party_id, pt.name, pt.phone, `+balanceCols+`
		FROM (`+docsSQL(side)+`) d LEFT JOIN `+partyTable(side)+` pt ON pt.id=d.party_id
		WHERE d.farm_id=$1
		GROUP BY d.party_id, pt.name, pt.phone
		HAVING sum(GREATEST(d.total - d.paid, 0)) > 0
		ORDER BY 6 DESC, 2`, farmID, s.today())
	if err != nil {
		return nil, err
	}
	out := &Summary{Side: side, Items: []PartyBalance{}}
	for rows.Next() {
		var b PartyBalance
		if err := scanBalance(rows, &b); err != nil {
			rows.Close()
			return nil, err
		}
		out.OutstandingVND = out.OutstandingVND.Add(b.OutstandingVND)
		out.OverdueVND = out.OverdueVND.Add(b.OverdueVND)
		out.Items = append(out.Items, b)
	}
	rows.Close()
	return out, rows.Err()
}

// partyFilter: NoParty là nhóm chứng từ không ghi đối tác.
func partyFilter(party *uuid.UUID) string {
	if party == nil {
		return `d.party_id IS NULL`
	}
	return `d.party_id = $3`
}

func partyArgs(farmID uuid.UUID, today string, party *uuid.UUID) []any {
	if party == nil {
		return []any{farmID, today}
	}
	return []any{farmID, today, *party}
}

// Detail là sổ chi tiết của một đối tác: chứng từ (còn nợ trước) và lịch sử thanh toán.
func (s *Service) Detail(ctx context.Context, farmID uuid.UUID, side Side, party *uuid.UUID) (*Detail, error) {
	today := s.today()
	args := partyArgs(farmID, today, party)
	out := &Detail{Side: side, Documents: []Document{}, Payments: []Payment{}}
	if party != nil {
		var name string
		var phone *string
		err := s.db.QueryRow(ctx, `SELECT name, phone FROM `+partyTable(side)+` WHERE id=$1 AND farm_id=$2 AND deleted_at IS NULL`,
			*party, farmID).Scan(&name, &phone)
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, httpx.ErrNotFound
		}
		if err != nil {
			return nil, err
		}
		out.Party = PartyBalance{PartyID: party, PartyName: name, Phone: phone}
	} else {
		out.Party = PartyBalance{PartyName: partyName(nil, nil)}
	}
	var b PartyBalance
	err := s.db.QueryRow(ctx, `SELECT NULL::uuid, NULL::text, NULL::text, `+balanceCols+`
		FROM (`+docsSQL(side)+`) d WHERE d.farm_id=$1 AND `+partyFilter(party), args...).Scan(
		&b.PartyID, new(*string), &b.Phone, &b.TotalVND, &b.PaidVND, &b.OutstandingVND, &b.OverdueVND, &b.OpenCount, &b.OldestOpenOn, &b.NextDueOn)
	if err != nil {
		return nil, err
	}
	b.PartyID, b.PartyName, b.Phone = out.Party.PartyID, out.Party.PartyName, out.Party.Phone
	out.Party = b

	rows, err := s.db.Query(ctx, `SELECT d.id, d.on_date::text, d.due_on::text, d.title, d.total, d.paid,
			GREATEST(d.total - d.paid, 0), COALESCE(d.total > d.paid AND d.due_on < $2::date, false)
		FROM (`+docsSQL(side)+`) d WHERE d.farm_id=$1 AND `+partyFilter(party)+`
		ORDER BY (d.total > d.paid) DESC, d.on_date DESC, d.created_at DESC LIMIT 100`, args...)
	if err != nil {
		return nil, err
	}
	out.Documents, err = pgx.CollectRows(rows, pgx.RowToStructByPos[Document])
	if err != nil {
		return nil, err
	}
	if out.Documents == nil {
		out.Documents = []Document{}
	}

	payTable, docCol := "payments", "sale_id"
	if side == Payables {
		payTable, docCol = "supplier_payments", "purchase_id"
	}
	prows, err := s.db.Query(ctx, `SELECT pm.id, pm.`+docCol+`, pm.paid_on::text, pm.amount_vnd, pm.method, pm.notes
		FROM `+payTable+` pm JOIN (`+docsSQL(side)+`) d ON d.id = pm.`+docCol+`
		WHERE d.farm_id=$1 AND `+partyFilter(party)+` AND pm.deleted_at IS NULL AND $2::text IS NOT NULL
		ORDER BY pm.paid_on DESC, pm.created_at DESC LIMIT 100`, args...)
	if err != nil {
		return nil, err
	}
	out.Payments, err = pgx.CollectRows(prows, pgx.RowToStructByPos[Payment])
	if out.Payments == nil {
		out.Payments = []Payment{}
	}
	return out, err
}

type PayInput struct {
	ID        *uuid.UUID `json:"id"`
	PaidOn    string     `json:"paid_on"`
	AmountVND string     `json:"amount_vnd"`
	Method    *string    `json:"method"`
	Notes     *string    `json:"notes"`
}

// Pay ghi một lần thu/trả theo đối tác và phân bổ vào các chứng từ còn nợ, cũ nhất trước
// (phải trả: hạn trả sớm nhất trước). Mỗi phần tạo một dòng thanh toán gắn với chứng từ;
// id dòng đầu là id client gửi để gửi lại không ghi hai lần.
func (s *Service) Pay(ctx context.Context, farmID uuid.UUID, side Side, party *uuid.UUID, in PayInput) (*Detail, error) {
	d := map[string]string{}
	if !dbutil.ValidDate(in.PaidOn) {
		d["paid_on"] = "invalid_date"
	}
	amt, ok := dbutil.ParsePositive(in.AmountVND)
	if !ok {
		d["amount_vnd"] = "invalid_number"
	}
	if len(d) > 0 {
		return nil, httpx.Validation("Thông tin thanh toán chưa hợp lệ", d)
	}
	amt = dbutil.RoundVND(amt)
	id := uuid.New()
	if in.ID != nil {
		id = *in.ID
	}
	payTable, docTable := "payments", "sales"
	if side == Payables {
		payTable, docTable = "supplier_payments", "purchases"
	}
	err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		existed, err := dbutil.ClaimID(ctx, tx, payTable, farmID, id)
		if err != nil || existed {
			return err
		}
		if party != nil {
			if err := dbutil.EnsureInFarm(ctx, tx, partyTable(side), farmID, *party, "party_id"); err != nil {
				return err
			}
		}
		// Khóa chứng từ của đối tác để hai lần ghi đồng thời không trả vượt.
		if _, err := tx.Exec(ctx, `SELECT 1 FROM `+docTable+` WHERE id IN (SELECT d.id FROM (`+docsSQL(side)+`) d
			WHERE d.farm_id=$1 AND `+partyFilter(party)+` AND $2::text IS NOT NULL) FOR UPDATE`, partyArgs(farmID, s.today(), party)...); err != nil {
			return err
		}
		rows, err := tx.Query(ctx, `SELECT d.id, d.total - d.paid FROM (`+docsSQL(side)+`) d
			WHERE d.farm_id=$1 AND `+partyFilter(party)+` AND d.total > d.paid AND $2::text IS NOT NULL
			ORDER BY d.due_on NULLS LAST, d.on_date, d.created_at`, partyArgs(farmID, s.today(), party)...)
		if err != nil {
			return err
		}
		type open struct {
			id  uuid.UUID
			due decimal.Decimal
		}
		docs, err := pgx.CollectRows(rows, func(r pgx.CollectableRow) (open, error) {
			var o open
			err := r.Scan(&o.id, &o.due)
			return o, err
		})
		if err != nil {
			return err
		}
		total := decimal.Zero
		for _, o := range docs {
			total = total.Add(o.due)
		}
		if amt.GreaterThan(total) {
			return ErrOverpaid
		}
		left := amt
		for i, o := range docs {
			if !left.IsPositive() {
				break
			}
			part := decimal.Min(left, o.due)
			pid := id
			if i > 0 {
				pid = uuid.NewSHA1(id, []byte("split-"+dbutil.Itoa(i)))
			}
			if side == Payables {
				_, err = tx.Exec(ctx, `INSERT INTO supplier_payments (id, farm_id, purchase_id, paid_on, amount_vnd, method, notes)
					VALUES ($1,$2,$3,$4::date,$5,$6,$7)`, pid, farmID, o.id, in.PaidOn, part, dbutil.NZ(in.Method), dbutil.NZ(in.Notes))
			} else {
				_, err = tx.Exec(ctx, `INSERT INTO payments (id, farm_id, sale_id, paid_on, amount_vnd, is_deposit, method, notes)
					VALUES ($1,$2,$3,$4::date,$5,false,$6,$7)`, pid, farmID, o.id, in.PaidOn, part, dbutil.NZ(in.Method), dbutil.NZ(in.Notes))
			}
			if err != nil {
				return err
			}
			left = left.Sub(part)
		}
		return nil
	})
	if err != nil {
		return nil, err
	}
	return s.Detail(ctx, farmID, side, party)
}
