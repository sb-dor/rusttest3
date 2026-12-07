#ifndef NATIVE_H
#define NATIVE_H

#include <stdarg.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdlib.h>

/**
 * Складывает два числа.
 */
int64_t native_add(int64_t a, int64_t b);

/**
 * Возвращает "Привет, <name>!". Строку освободить через `native_free_string`.
 *
 * # Safety
 * `name` — валидная C-строка в UTF-8.
 */
char *native_greet(const char *name);

/**
 * Освобождает строку из `native_greet`.
 *
 * # Safety
 * `s` получена из `native_greet` и ещё не освобождена.
 */
void native_free_string(char *s);

/**
 * Прибавляет `delta` и возвращает новое значение.
 */
int64_t counter_add(int64_t delta);

/**
 * Сбрасывает счётчик в 0 и возвращает 0.
 */
int64_t counter_reset(void);

/**
 * Текущее значение.
 */
int64_t counter_value(void);

#endif  /* NATIVE_H */
