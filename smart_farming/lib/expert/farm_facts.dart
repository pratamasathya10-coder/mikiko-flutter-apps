import '../models/models.dart';

/// Mengubah [Farm] menjadi kumpulan fakta untuk mesin pakar.
///
/// Fakta sensor hanya dimasukkan bila sensornya benar-benar ada di
/// [Farm.metrics]. Tanpa itu, getter seperti [Farm.soilMoisture] mengembalikan
/// 0 untuk sensor yang tidak ada, dan nilai palsu itu akan memicu aturan.
Map<String, Object> factsFromFarm(Farm farm) {
  final facts = <String, Object>{
    'moisture_threshold': farm.moistureThreshold,
    'irrigation_duration_min': farm.irrigationDurationMinutes,
    'pump_on': farm.pumpOn,
    'auto_irrigation': farm.autoIrrigation,
    'crop': farm.crop,
  };

  void addSensor(SensorType type, String key) {
    if (farm.metrics.containsKey(type)) {
      facts[key] = farm.value(type);
    }
  }

  addSensor(SensorType.soilMoisture, 'soil_moisture');
  addSensor(SensorType.temperature, 'temperature');
  addSensor(SensorType.humidity, 'humidity');
  addSensor(SensorType.pressure, 'pressure');
  addSensor(SensorType.rain, 'rain');
  return facts;
}
