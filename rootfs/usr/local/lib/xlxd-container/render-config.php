<?php
// Keep the saved INI intact; environment settings override only the runtime copy.
$code = file_get_contents($argv[1]);
if ($code === false) {
    throw new RuntimeException('Cannot read saved xlxd.ini');
}
$overrides = [];
foreach (['XLXNUM' => 'CALLSIGN', 'XLXD_BIND' => 'LISTEN_IP', 'XLXD_AMBE_IP' => 'TRANSCODER_HOST'] as $env => $key) {
    $value = getenv($env);
    if ($value === false) {
        continue;
    }
    $valid = match ($key) {
        'CALLSIGN' => preg_match('/^XLX[A-Z0-9]{3}$/D', $value),
        'LISTEN_IP' => filter_var($value, FILTER_VALIDATE_IP, FILTER_FLAG_IPV4) !== false,
        'TRANSCODER_HOST' => preg_match('/^[a-zA-Z0-9][a-zA-Z0-9._-]*$/D', $value),
    };
    if (!$valid) {
        throw new RuntimeException('Invalid ' . $env);
    }
    $overrides[] = $key . '=' . $value;
}
if ($overrides) {
    $code .= "\n# Container environment overrides\n[Reflector]\n" . implode("\n", $overrides) . "\n";
}
if (file_put_contents($argv[2], $code) === false) {
    throw new RuntimeException('Cannot write runtime xlxd.ini');
}
chmod($argv[2], 0600);
