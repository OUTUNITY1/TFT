package com.tft.helper.ui

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.Button
import androidx.compose.material3.Checkbox
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import com.tft.helper.data.CompRepository
import com.tft.helper.logic.ChampionInfo
import kotlinx.coroutines.delay

@Composable
fun HomeScreen(onStart: () -> Unit, onStop: () -> Unit) {
    val owned by CompRepository.owned.collectAsState()
    var champs by remember { mutableStateOf<List<ChampionInfo>>(emptyList()) }
    var gold by remember { mutableStateOf("") }
    var level by remember { mutableStateOf("") }
    var hp by remember { mutableStateOf("") }

    fun pushManual() {
        CompRepository.setManual(gold.toIntOrNull(), level.toIntOrNull(), hp.toIntOrNull())
    }

    LaunchedEffect(Unit) {
        while (!CompRepository.ready) delay(100)
        champs = CompRepository.champions
    }

    Column(Modifier.fillMaxSize().padding(16.dp)) {
        Text("TFT Helper - Set 19", style = MaterialTheme.typography.headlineSmall)
        Spacer(Modifier.height(8.dp))

        Text(
            "Cần quyền: (1) Hiển thị trên ứng dụng khác để vẽ bong bóng và bảng gợi ý. " +
                "(2) Chụp màn hình để đọc Shop và Board. Ảnh chỉ xử lý trong RAM, không lưu, không gửi đi.",
            style = MaterialTheme.typography.bodySmall,
        )
        Spacer(Modifier.height(8.dp))

        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Button(onClick = onStart) { Text("Bật bong bóng") }
            OutlinedButton(onClick = onStop) { Text("Tắt") }
        }

        Spacer(Modifier.height(12.dp))
        Text("Số liệu nhập tay (để trống = dùng OCR):", style = MaterialTheme.typography.titleSmall)
        Spacer(Modifier.height(4.dp))
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            OutlinedTextField(
                value = gold,
                onValueChange = { gold = it.filter(Char::isDigit).take(3); pushManual() },
                label = { Text("Vàng") },
                singleLine = true,
                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                modifier = Modifier.weight(1f),
            )
            OutlinedTextField(
                value = level,
                onValueChange = { level = it.filter(Char::isDigit).take(1); pushManual() },
                label = { Text("Lv") },
                singleLine = true,
                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                modifier = Modifier.weight(1f),
            )
            OutlinedTextField(
                value = hp,
                onValueChange = { hp = it.filter(Char::isDigit).take(3); pushManual() },
                label = { Text("Máu") },
                singleLine = true,
                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                modifier = Modifier.weight(1f),
            )
        }

        Spacer(Modifier.height(12.dp))
        Text("Tướng đang có (tick tay):", style = MaterialTheme.typography.titleMedium)
        Spacer(Modifier.height(4.dp))

        if (champs.isEmpty()) {
            Text("Chưa có dữ liệu tướng Set 19. Điền assets/champions_set19.json (xem README).")
        } else {
            LazyColumn(Modifier.weight(1f)) {
                items(champs) { c ->
                    Row(
                        Modifier
                            .fillMaxWidth()
                            .clickable { CompRepository.toggle(c.name) }
                            .padding(vertical = 4.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Checkbox(
                            checked = c.name in owned,
                            onCheckedChange = { CompRepository.toggle(c.name) },
                        )
                        Text("${c.name} · ${c.cost} vàng")
                    }
                }
            }
        }
    }
}
