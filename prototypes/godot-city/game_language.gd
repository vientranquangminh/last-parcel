extends RefCounted

const DEFAULT := "en"
const SETTINGS_PATH := "user://preferences.cfg"
const CATALOG := {
	"SHIFT": ["Shift %02d", "Ca %02d"],
	"COINS": ["%d coins", "%d xu"],
	"PLAN_ROUTE": ["Plan your route", "Lập tuyến giao"],
	"OUT_FOR_DELIVERY": ["Out for delivery", "Xe đang giao hàng"],
	"DISTRICTS": ["%d/%d districts", "%d/%d khu"],
	"RESIDENTIAL": ["Residential", "Khu dân cư"],
	"COMMERCIAL": ["Market district", "Phố thương mại"],
	"INDUSTRIAL": ["Industrial district", "Khu công nghiệp"],
	"HOME": ["Pink House", "Nhà Hồng"],
	"BAKERY": ["Bakery", "Tiệm Bánh"],
	"MARKET": ["Morning Market", "Chợ Sáng"],
	"CAFE": ["Coffee Shop", "Quán Cà Phê"],
	"WORKSHOP": ["Assembly Shop", "Xưởng Lắp Ráp"],
	"WAREHOUSE": ["Warehouse", "Kho Vận"],
	"HOME_PIN": ["PH", "NH"],
	"BAKERY_PIN": ["BK", "TB"],
	"MARKET_PIN": ["MM", "CS"],
	"CAFE_PIN": ["CF", "CF"],
	"WORKSHOP_PIN": ["AS", "XR"],
	"WAREHOUSE_PIN": ["WH", "KV"],
	"ORDER_DUE": ["%d coins · Due %d min", "%d xu · Hạn %d phút"],
	"ORDER_ETA": ["%d min · %d coins", "Phút %d · %d xu"],
	"EXPAND": ["Unlock · %d coins", "Mở khu · %d xu"],
	"EXPANSION_GOAL": ["%s  ·  %d/%d coins", "%s  ·  %d/%d xu"],
	"NEED_COINS": ["Earn %d more coins to unlock %s.", "Kiếm thêm %d xu để mở %s."],
	"DISPATCH": ["Dispatch", "Xuất phát"],
	"SKIP": ["See results", "Đến kết quả"],
	"PLAN_HINT": ["Tap the stops in your delivery order.", "Chạm các điểm giao theo thứ tự bạn muốn."],
	"PLAN_TOTAL": ["Expected payout %d coins", "Dự kiến nhận %d xu"],
	"PLAN_LATE": ["Expected payout %d coins · Late stops %d", "Dự kiến nhận %d xu · Giao trễ %d đơn"],
	"UNLOCKED": ["%s unlocked · 2 new addresses", "Đã mở %s · Thêm 2 địa chỉ"],
	"DRIVING": ["The van follows the stops in order.", "Xe đang giao theo thứ tự đã chọn."],
	"SETTLED": ["Delivered %d · +%d coins", "Đã giao %d đơn · +%d xu"],
}

var locale := DEFAULT
var _settings: ConfigFile
var _settings_path: String


func _init(settings_path: String = SETTINGS_PATH) -> void:
	_settings_path = settings_path
	_settings = ConfigFile.new()
	_settings.load(_settings_path)
	var stored: String = _settings.get_value("game", "locale", DEFAULT)
	if stored == "vi":
		locale = stored


func set_locale(value: String) -> bool:
	if value not in ["en", "vi"] or value == locale:
		return false
	locale = value
	_settings.set_value("game", "locale", value)
	if _settings.save(_settings_path) != OK:
		push_warning("Could not save the language preference.")
	return true


func message(key: String, args: Array = []) -> String:
	var pair: Array = CATALOG[key]
	var localized: String = pair[1] if locale == "vi" else pair[0]
	return localized if args.is_empty() else localized % args
