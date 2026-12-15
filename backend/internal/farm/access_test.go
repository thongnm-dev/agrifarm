package farm

import "testing"

func TestRolePermissions(t *testing.T) {
	type row struct {
		role Role
		perm Permission
		want bool
	}
	rows := []row{
		{RoleOwner, PermManageFarm, true},
		{RoleManager, PermManageFarm, false},
		{RoleManager, PermConfirm, true},
		{RoleManager, PermViewFinance, true},
		{RoleWorker, PermWriteDraft, true},
		{RoleWorker, PermConfirm, false},
		{RoleWorker, PermViewFinance, false}, // công nhân không thấy số tiền
		{RoleViewer, PermViewFinance, true},
		{RoleViewer, PermWriteDraft, false},
		{Role("UNKNOWN"), PermRead, false},
	}
	for _, r := range rows {
		if got := r.role.Can(r.perm); got != r.want {
			t.Errorf("%s.Can(%d) = %v, want %v", r.role, r.perm, got, r.want)
		}
	}
}
