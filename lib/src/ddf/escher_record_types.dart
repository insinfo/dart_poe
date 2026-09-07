// Port of org.apache.poi.ddf.EscherRecordTypes
library;

/// Constants and identifiers for Escher Drawing Drawing Format records ([MS-ODRAW]).
class EscherRecordTypes {
  EscherRecordTypes._();

  // Containers (version == 0x0F)
  static const int dggContainer = 0xF000;
  static const int bstoreContainer = 0xF001;
  static const int dgContainer = 0xF002;
  static const int spgrContainer = 0xF003;
  static const int spContainer = 0xF004;
  static const int solverContainer = 0xF005;

  // Atoms
  static const int dgg = 0xF006;
  static const int bse = 0xF007;
  static const int dg = 0xF008;
  static const int spgr = 0xF009;
  static const int sp = 0xF00A;
  static const int opt = 0xF00B;
  static const int textbox = 0xF00C;
  static const int clientTextbox = 0xF00D;
  static const int childAnchor = 0xF00F;
  static const int clientAnchor = 0xF010;
  static const int clientData = 0xF011;

  // BLIPs (pictures)
  static const int blipEmf = 0xF01A;
  static const int blipWmf = 0xF01B;
  static const int blipPict = 0xF01C;
  static const int blipJpeg = 0xF01D;
  static const int blipPng = 0xF01E;
  static const int blipDib = 0xF01F;
  static const int blipTiff = 0xF029;

  static const int splitMenuColors = 0xF11E;
  static const int tertiaryOpt = 0xF122;
  static const int unknown = 0xFFFF;

  static String getRecordName(int recordId) {
    switch (recordId) {
      case dggContainer: return 'DggContainer';
      case bstoreContainer: return 'BStoreContainer';
      case dgContainer: return 'DgContainer';
      case spgrContainer: return 'SpgrContainer';
      case spContainer: return 'SpContainer';
      case solverContainer: return 'SolverContainer';
      case dgg: return 'Dgg';
      case bse: return 'BSE';
      case dg: return 'Dg';
      case spgr: return 'Spgr';
      case sp: return 'Sp';
      case opt: return 'Opt';
      case textbox: return 'Textbox';
      case clientTextbox: return 'ClientTextbox';
      case childAnchor: return 'ChildAnchor';
      case clientAnchor: return 'ClientAnchor';
      case clientData: return 'ClientData';
      case blipEmf: return 'BlipEmf';
      case blipWmf: return 'BlipWmf';
      case blipJpeg: return 'BlipJpeg';
      case blipPng: return 'BlipPng';
      case blipDib: return 'BlipDib';
      default: return 'EscherRecord_0x${recordId.toRadixString(16)}';
    }
  }
}
