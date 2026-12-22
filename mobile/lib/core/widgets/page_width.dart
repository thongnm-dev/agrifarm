import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Bề ngang nội dung tối đa của một cột (form, danh sách) trên máy tính bảng.
const maxContentWidth = 640.0;

/// Từ bề ngang này thì xếp danh sách thẻ thành hai cột.
const twoColumnWidth = 700.0;

/// Đệm của danh sách cả màn: 16 hai bên trên điện thoại; trên máy tính bảng tự nới để nội dung nằm giữa
/// và không rộng quá [maxWidth]. Dùng đệm thay vì bọc danh sách để vẫn cuộn được ở hai mép.
/// Chỉ dùng cho danh sách chiếm hết bề ngang màn, không dùng trong hộp thoại hay bảng trượt.
EdgeInsets pagePadding(BuildContext context, {double top = 16, double bottom = 16, double maxWidth = maxContentWidth}) {
  final side = math.max(16.0, (MediaQuery.sizeOf(context).width - maxWidth) / 2);
  return EdgeInsets.fromLTRB(side, top, side, bottom);
}

bool isWidePage(BuildContext context) => MediaQuery.sizeOf(context).width >= twoColumnWidth;

/// Chữ hệ thống từ khoảng 130%: các dòng "tên bên trái, số tiền bên phải" đưa số xuống dòng dưới.
bool isLargeText(BuildContext context) => MediaQuery.textScalerOf(context).scale(10) >= 12.5;
