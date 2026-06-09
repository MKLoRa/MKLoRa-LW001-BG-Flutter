/// App-level options mirrored from native `LoRaLW001MainActivity` intent extras.
class Lw001AppConfig {
  Lw001AppConfig._();

  /// 0 → `PosGpsFixActivity`, non-zero → `PosGpsFixLActivity`.
  static int gpsFixType = 0;
}
