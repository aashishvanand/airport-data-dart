/// Retired spellings of a time zone's name and the location's current name, from
/// the "Alternate names for the same location" section of the IANA tz database's
/// 'backward' file. Same table as `TZ_RENAMES` in airport-data-js.
///
/// Only true renames belong here. Zones IANA merged into another
/// (America/Yellowknife into America/Edmonton) keep their own name: the airport
/// is still in that place.
const Map<String, String> timeZoneRenames = {
  'Africa/Asmera': 'Africa/Asmara',
  'America/Godthab': 'America/Nuuk',
  'Asia/Ashkhabad': 'Asia/Ashgabat',
  'Asia/Calcutta': 'Asia/Kolkata',
  'Asia/Chungking': 'Asia/Chongqing',
  'Asia/Dacca': 'Asia/Dhaka',
  'Asia/Istanbul': 'Europe/Istanbul',
  'Asia/Katmandu': 'Asia/Kathmandu',
  'Asia/Macao': 'Asia/Macau',
  'Asia/Rangoon': 'Asia/Yangon',
  'Asia/Saigon': 'Asia/Ho_Chi_Minh',
  'Asia/Thimbu': 'Asia/Thimphu',
  'Asia/Ujung_Pandang': 'Asia/Makassar',
  'Asia/Ulan_Bator': 'Asia/Ulaanbaatar',
  'Atlantic/Faeroe': 'Atlantic/Faroe',
  'Europe/Kiev': 'Europe/Kyiv',
  'Europe/Nicosia': 'Asia/Nicosia',
  'Pacific/Ponape': 'Pacific/Pohnpei',
  'Pacific/Truk': 'Pacific/Chuuk',
};

/// The current name for a retired spelling, else [name] itself.
String currentTimeZoneName(String name) => timeZoneRenames[name] ?? name;
