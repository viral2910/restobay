import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

class PrinterService {
  static final PrinterService instance = PrinterService._();
  PrinterService._();

  Future<List<BluetoothInfo>> scanDevices() async {
    final enabled = await PrintBluetoothThermal.bluetoothEnabled;
    if (!enabled) return [];
    return await PrintBluetoothThermal.pairedBluetooths;
  }

  Future<bool> connect(String macAddress) async {
    return await PrintBluetoothThermal.connect(macPrinterAddress: macAddress);
  }

  Future<bool> get isConnected => PrintBluetoothThermal.connectionStatus;

  Future<void> disconnect() async {
    await PrintBluetoothThermal.disconnect;
  }

  Future<bool> printKot({
    required String kotNo,
    required String tableName,
    required List<Map<String, dynamic>> items,
    required DateTime time,
    int paperWidth = 80,
  }) async {
    final connected = await isConnected;
    if (!connected) return false;

    final profile = await CapabilityProfile.load();
    final paper = paperWidth == 58 ? PaperSize.mm58 : PaperSize.mm80;
    final gen = Generator(paper, profile);
    List<int> bytes = [];

    bytes += gen.text('KOT',
        styles: const PosStyles(
          align: PosAlign.center,
          bold: true,
          height: PosTextSize.size2,
          width: PosTextSize.size2,
        ));
    bytes += gen.hr();
    bytes += gen.text('KOT No: $kotNo', styles: const PosStyles(bold: true));
    bytes += gen.text('Table : $tableName');
    bytes += gen.text(
        'Time  : ${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}');
    bytes += gen.hr();

    for (final item in items) {
      final name = item['name']?.toString() ?? item['item_name']?.toString() ?? '';
      final qty  = item['quantity']?.toString() ?? item['qty']?.toString() ?? '1';
      bytes += gen.row([
        PosColumn(text: name, width: 9),
        PosColumn(
            text: 'x$qty',
            width: 3,
            styles: const PosStyles(align: PosAlign.right, bold: true)),
      ]);
      final addons = item['kot_item_addons'];
      if (addons is List) {
        for (final a in addons) {
          final aName = a['name']?.toString() ?? '';
          if (aName.isNotEmpty) {
            bytes += gen.text('  + $aName',
                styles: const PosStyles());
          }
        }
      }
    }

    bytes += gen.hr();
    bytes += gen.text('** KITCHEN COPY **',
        styles: const PosStyles(align: PosAlign.center));
    bytes += gen.feed(3);
    bytes += gen.cut();

    return await PrintBluetoothThermal.writeBytes(bytes);
  }
}
