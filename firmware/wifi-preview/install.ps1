param([Parameter(Mandatory = $true)][string]$FirmwareRoot)

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath $FirmwareRoot).Path
$main = Join-Path $root 'main'
$source = Join-Path $main 'main.c'
$cmake = Join-Path $main 'CMakeLists.txt'
$code = [IO.File]::ReadAllText($source)
$config = [IO.File]::ReadAllText($cmake)
if (!$code.Contains('#include "wifi_preview.h"')) {
    foreach ($anchor in '#include "serial_stream.h"', 'serial_stream_push(&frame);',
             'ESP_ERROR_CHECK(glove_wifi_init());ESP_ERROR_CHECK(glove_link_init());') {
        if (!$code.Contains($anchor)) { throw "Expected firmware anchor missing: $anchor" }
    }
    $newline = if ($code.Contains("`r`n")) { "`r`n" } else { "`n" }
    $code = $code.Replace('#include "serial_stream.h"', '#include "serial_stream.h"' + $newline + '#include "wifi_preview.h"')
    $code = $code.Replace('serial_stream_push(&frame);', 'serial_stream_push(&frame);' + $newline + '        wifi_preview_push(&frame);')
    $code = $code.Replace('ESP_ERROR_CHECK(glove_wifi_init());ESP_ERROR_CHECK(glove_link_init());',
        ('ESP_ERROR_CHECK(glove_wifi_init());',
         '    if (wifi_preview_init() != ESP_OK) ESP_LOGW(TAG, "Wi-Fi preview unavailable");',
         '    ESP_ERROR_CHECK(glove_link_init());' -join $newline))
}
if (!$code.Contains('wifi_preview_publish_cloud(')) {
    $nl = if ($code.Contains("`r`n")) { "`r`n" } else { "`n" }
    function Replace-Anchor($before, $after) {
        if (!$script:code.Contains($before)) { throw "Expected cloud preview anchor missing: $before" }
        $script:code = $script:code.Replace($before, $after)
    }
    Replace-Anchor 'static esp_err_t play_model_result(cJSON *result, const char *session, int64_t stop_us)' (
        ([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'cloud_preview.inc')).TrimEnd()) + $nl + $nl +
        'static esp_err_t play_model_result(cJSON *result, const char *session, int64_t stop_us)')
    Replace-Anchor '    int64_t received_us = esp_timer_get_time();' (
        '    int64_t received_us = esp_timer_get_time();' + $nl +
        '    wifi_preview_remember_result(result, session, (received_us - stop_us) / 1000);')
    Replace-Anchor '    s_phase = "playing";' (
        '    s_phase = "playing";' + $nl +
        '    wifi_preview_publish_cloud(received_us, strtoull(session, NULL, 16), true, true, true);')
    Replace-Anchor '        if (session != last_session) {' (
        '        wifi_preview_publish_cloud(now, session, busy, ready && glove_wifi_has_ip(), false);' + $nl +
        '        if (session != last_session) {')
    Replace-Anchor 'gpio_config_t config={.pin_bit_mask=1ULL<<5' 'gpio_config_t config={.pin_bit_mask=(1ULL<<4)|(1ULL<<5)'
    Replace-Anchor 'gpio_get_level(5)' '(gpio_get_level(4) && gpio_get_level(5))'
    Replace-Anchor 'GPIO5' 'GPIO4/5'
}
# Refresh the embedded preview when upgrading a previously integrated project.
$start = $code.IndexOf('/* Inserted into the model task in main.c by install.ps1. */')
if ($start -ge 0) {
    $end = $code.IndexOf('static esp_err_t play_model_result(', $start)
    if ($end -lt 0) { throw 'Missing model result handler' }
    $preview = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'cloud_preview.inc'))
    if ($code.Contains('#include "button_controls.inc"')) {
        $preview = $preview.Replace('    char *json = cJSON_PrintUnformatted(root);', '    button_controls_status(root);' + "`n" + '    char *json = cJSON_PrintUnformatted(root);')
    }
    $code = $code.Substring(0,$start) + $preview + "`n" + $code.Substring($end)
}
if (!$code.Contains('#include "button_controls.inc"')) {
    $task = '(?s)static void button_task\(void \*unused\).*?(?=static void acquisition_task\()'
    if ([regex]::Matches($code, $task).Count -ne 1) { throw 'Expected button task missing.' }
    $code = [regex]::Replace($code, $task, '#include "button_controls.inc"' + "`n`n")
    $anchor = 'cJSON_AddBoolToObject(root, "busy", busy);'
    if (!$code.Contains($anchor)) { throw 'Expected cloud status fields missing.' }
    $code = $code.Replace($anchor, $anchor + "`n    button_controls_status(root);")
    $command = 'if(!strcmp(line,"record")||!strcmp(line,"toggle")){toggle_recording();continue;}'
    if (!$code.Contains($command)) { throw 'Expected serial recording command missing.' }
    $code = $code.Replace($command, $command.Replace('toggle_recording()', 'button_controls_request_serial()'))
}
if (!$config.Contains('"wifi_preview.c"')) {
    if (!$config.Contains('PRIV_REQUIRES bt') -or !$config.Contains('"serial_stream.c"')) {
        throw 'Expected firmware CMake anchors missing.'
    }
    $config = $config.Replace('PRIV_REQUIRES bt', 'PRIV_REQUIRES bt lwip')
    $config = $config.Replace('"serial_stream.c"', '"serial_stream.c" "wifi_preview.c"')
}
foreach ($name in 'wifi_preview.c', 'wifi_preview.h', 'button_controls.inc') {
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot $name) -Destination (Join-Path $main $name) -Force
}
$scanPatch = Join-Path $PSScriptRoot 'blufi-scan-reconnect.patch'
& git -C $root apply --check $scanPatch 2>$null
if ($LASTEXITCODE -eq 0) {
    & git -C $root apply $scanPatch
    if ($LASTEXITCODE -ne 0) { throw 'Could not apply the BluFi scan patch.' }
} else {
    & git -C $root apply --reverse --check $scanPatch 2>$null
    if ($LASTEXITCODE -ne 0) { throw 'The BluFi scan patch does not match main/glove_wifi.c.' }
}
$utf8 = [Text.UTF8Encoding]::new($false)
[IO.File]::WriteAllText($source, $code, $utf8)
[IO.File]::WriteAllText($cmake, $config, $utf8)
Write-Output "Wi-Fi preview integrated in $root"
