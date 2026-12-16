<?php
declare(strict_types=1);

/**
 * Kalkulator Waktu Sholat (Standar Kemenag RI / MABIMS: Subuh 20°, Isya 18°, Ihtiyat +2 menit)
 * Mendukung mode 'otomatis' (berdasarkan koordinat GPS + koreksi menit) maupun 'manual'.
 */
class PrayerTimeCalculator
{
    public static function getTodaySchedule(array $config, ?string $dateStr = null): array
    {
        $dateStr = $dateStr ?: date('Y-m-d');
        $timestamp = strtotime($dateStr);
        $year  = (int) date('Y', $timestamp);
        $month = (int) date('n', $timestamp);
        $day   = (int) date('j', $timestamp);

        if (($config['mode'] ?? 'otomatis') === 'manual') {
            $jadwal = [
                'imsak'   => $config['manual_imsak'] ?? '04:25',
                'subuh'   => $config['manual_subuh'] ?? '04:35',
                'syuruq'  => $config['manual_syuruq'] ?? '05:50',
                'dzuhur'  => $config['manual_dzuhur'] ?? '11:55',
                'ashar'   => $config['manual_ashar'] ?? '15:15',
                'maghrib' => $config['manual_maghrib'] ?? '17:58',
                'isya'    => $config['manual_isya'] ?? '19:10',
            ];
        } else {
            $lat = (float) ($config['latitude'] ?? -8.0185000);
            $lng = (float) ($config['longitude'] ?? 112.6275000);
            $tz  = 7.0; // WIB default, sesuaikan jika WITA/WIT
            if ($lng >= 114.0 && $lng < 134.0) {
                $tz = 8.0;
            } elseif ($lng >= 134.0) {
                $tz = 9.0;
            }

            $raw = self::calculateKemenag($year, $month, $day, $lat, $lng, $tz);

            $jadwal = [
                'imsak'   => self::addMinutes($raw['subuh'], -10 + (int) ($config['koreksi_subuh'] ?? 0)),
                'subuh'   => self::addMinutes($raw['subuh'], (int) ($config['koreksi_subuh'] ?? 0)),
                'syuruq'  => self::addMinutes($raw['syuruq'], (int) ($config['koreksi_syuruq'] ?? 0)),
                'dzuhur'  => self::addMinutes($raw['dzuhur'], (int) ($config['koreksi_dzuhur'] ?? 0)),
                'ashar'   => self::addMinutes($raw['ashar'], (int) ($config['koreksi_ashar'] ?? 0)),
                'maghrib' => self::addMinutes($raw['maghrib'], (int) ($config['koreksi_maghrib'] ?? 0)),
                'isya'    => self::addMinutes($raw['isya'], (int) ($config['koreksi_isya'] ?? 0)),
            ];
        }

        return [
            'tanggal'       => $dateStr,
            'hari'          => self::getHariIndonesia((int) date('N', $timestamp)),
            'hijriah'       => self::toHijriString($year, $month, $day),
            'mode'          => $config['mode'] ?? 'otomatis',
            'metode_hisab'  => $config['metode_hisab'] ?? 'kemenag',
            'jadwal'        => $jadwal,
            'iqomah'        => [
                'subuh'   => (int) ($config['iqomah_subuh'] ?? 12),
                'dzuhur'  => (int) ($config['iqomah_dzuhur'] ?? 10),
                'ashar'   => (int) ($config['iqomah_ashar'] ?? 10),
                'maghrib' => (int) ($config['iqomah_maghrib'] ?? 7),
                'isya'    => (int) ($config['iqomah_isya'] ?? 10),
            ],
            'durasi_sholat_menit' => (int) ($config['durasi_sholat_menit'] ?? 10),
            'config_detail'       => $config,
        ];
    }

    private static function calculateKemenag(int $y, int $m, int $d, float $lat, float $lng, float $tz): array
    {
        // Julian Day
        if ($m <= 2) {
            $y -= 1;
            $m += 12;
        }
        $A = floor($y / 100);
        $B = 2 - $A + floor($A / 4);
        $JD = floor(365.25 * ($y + 4716)) + floor(30.6001 * ($m + 1)) + $d + $B - 1524.5;

        $D = $JD - 2451545.0;
        $g = self::fixAngle(357.529 + 0.98560028 * $D);
        $q = self::fixAngle(280.459 + 0.98564736 * $D);
        $L = self::fixAngle($q + 1.915 * sin(deg2rad($g)) + 0.020 * sin(deg2rad(2 * $g)));

        $e = 23.439 - 0.00000036 * $D;
        $RA = rad2deg(atan2(cos(deg2rad($e)) * sin(deg2rad($L)), cos(deg2rad($L)))) / 15.0;
        $RA = self::fixHour($RA);

        $decl = rad2deg(asin(sin(deg2rad($e)) * sin(deg2rad($L))));
        $EqT = $q / 15.0 - $RA;
        if ($EqT > 12) {
            $EqT -= 24;
        } elseif ($EqT < -12) {
            $EqT += 24;
        }

        // Transit (Dzuhur)
        $noon = 12.0 + $tz - ($lng / 15.0) - $EqT;

        $subuh   = $noon - self::hourAngle($lat, $decl, -20.0) + (2.0 / 60.0); // Ihtiyat +2m
        $syuruq  = $noon - self::hourAngle($lat, $decl, -0.833) - (2.0 / 60.0);
        $dzuhur  = $noon + (2.0 / 60.0);
        $ashar   = $noon + self::asrHourAngle($lat, $decl, 1.0) + (2.0 / 60.0);
        $maghrib = $noon + self::hourAngle($lat, $decl, -0.833) + (2.0 / 60.0);
        $isya    = $noon + self::hourAngle($lat, $decl, -18.0) + (2.0 / 60.0);

        return [
            'subuh'   => self::floatToTime($subuh),
            'syuruq'  => self::floatToTime($syuruq),
            'dzuhur'  => self::floatToTime($dzuhur),
            'ashar'   => self::floatToTime($ashar),
            'maghrib' => self::floatToTime($maghrib),
            'isya'    => self::floatToTime($isya),
        ];
    }

    private static function hourAngle(float $lat, float $decl, float $alt): float
    {
        $cosH = (sin(deg2rad($alt)) - sin(deg2rad($lat)) * sin(deg2rad($decl)))
              / (cos(deg2rad($lat)) * cos(deg2rad($decl)));
        $cosH = max(-1.0, min(1.0, $cosH));
        return rad2deg(acos($cosH)) / 15.0;
    }

    private static function asrHourAngle(float $lat, float $decl, float $factor): float
    {
        $angle = -rad2deg(atan(1.0 / ($factor + tan(deg2rad(abs($lat - $decl))))));
        return self::hourAngle($lat, $decl, -$angle);
    }

    private static function floatToTime(float $hours): string
    {
        $hours = self::fixHour($hours);
        $totalMinutes = (int) round($hours * 60);
        $h = intdiv($totalMinutes, 60) % 24;
        $m = $totalMinutes % 60;
        return sprintf('%02d:%02d', $h, $m);
    }

    private static function addMinutes(string $hhmm, int $deltaMinutes): string
    {
        [$h, $m] = array_map('intval', explode(':', $hhmm));
        $total = ($h * 60 + $m + $deltaMinutes + 1440) % 1440;
        return sprintf('%02d:%02d', intdiv($total, 60), $total % 60);
    }

    private static function fixAngle(float $a): float
    {
        $a = $a - 360.0 * floor($a / 360.0);
        return $a < 0 ? $a + 360.0 : $a;
    }

    private static function fixHour(float $h): float
    {
        $h = $h - 24.0 * floor($h / 24.0);
        return $h < 0 ? $h + 24.0 : $h;
    }

    private static function getHariIndonesia(int $dayOfWeek): string
    {
        $map = [
            1 => 'Senin',
            2 => 'Selasa',
            3 => 'Rabu',
            4 => 'Kamis',
            5 => 'Jumat',
            6 => 'Sabtu',
            7 => 'Ahad',
        ];
        return $map[$dayOfWeek] ?? 'Senin';
    }

    private static function toHijriString(int $y, int $m, int $d): string
    {
        if ($m <= 2) {
            $y -= 1;
            $m += 12;
        }
        $a = intdiv($y, 100);
        $b = 2 - $a + intdiv($a, 4);
        $jd = (int) (floor(365.25 * ($y + 4716)) + floor(30.6001 * ($m + 1)) + $d + $b - 1524);
        $l = $jd - 1948440 + 10632;
        $n = intdiv($l - 1, 10631);
        $l = $l - 10631 * $n + 354;
        $j = (intdiv(10985 - $l, 5316)) * (intdiv(50 * $l, 17719))
           + (intdiv($l, 5670)) * (intdiv(43 * $l, 15238));
        $l = $l - (intdiv(30 - $j, 15)) * (intdiv(17719 * $j, 50))
           - (intdiv($j, 16)) * (intdiv(15238 * $j, 43)) + 29;
        $hMonth = intdiv(24 * $l, 709);
        $hDay   = $l - intdiv(709 * $hMonth, 24);
        $hYear  = 30 * $n + $j - 30;

        $bulanHijri = [
            1 => 'Muharram', 2 => 'Safar', 3 => 'Rabiul Awal', 4 => 'Rabiul Akhir',
            5 => 'Jumadil Awal', 6 => 'Jumadil Akhir', 7 => 'Rajab', 8 => 'Sya\'ban',
            9 => 'Ramadhan', 10 => 'Syawal', 11 => 'Dzulqa\'dah', 12 => 'Dzulhijjah',
        ];
        $namaBulan = $bulanHijri[$hMonth] ?? 'Muharram';
        return sprintf('%d %s %d H', $hDay, $namaBulan, $hYear);
    }
}
