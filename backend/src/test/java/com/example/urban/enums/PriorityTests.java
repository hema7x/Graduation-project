package com.example.urban.enums;

import org.junit.jupiter.api.Test;

import static org.assertj.core.api.Assertions.assertThat;

class PriorityTests {

    @Test
    void scoreDecidesThePriority() {
        assertThat(Priority.fromScore(42)).isEqualTo(Priority.LOW);
        assertThat(Priority.fromScore(45)).isEqualTo(Priority.MEDIUM);
        assertThat(Priority.fromScore(56)).isEqualTo(Priority.MEDIUM);
        assertThat(Priority.fromScore(58)).isEqualTo(Priority.HIGH);
    }
}
