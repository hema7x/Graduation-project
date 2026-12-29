package com.example.urban.config;

import com.example.urban.entity.Governorate;
import com.example.urban.repository.GovernorateRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.CommandLineRunner;
import org.springframework.stereotype.Component;

import java.util.List;

/** Adds the governorates of Egypt that are missing from the database when the app starts. */
@Component
@RequiredArgsConstructor
public class GovernorateSeeder implements CommandLineRunner {

    private static final List<GovernorateName> GOVERNORATES = List.of(
            new GovernorateName("Cairo", "القاهرة"),
            new GovernorateName("Giza", "الجيزة"),
            new GovernorateName("Alexandria", "الإسكندرية"),
            new GovernorateName("Qalyubia", "القليوبية"),
            new GovernorateName("Port Said", "بورسعيد"),
            new GovernorateName("Suez", "السويس"),
            new GovernorateName("Damietta", "دمياط"),
            new GovernorateName("Dakahlia", "الدقهلية"),
            new GovernorateName("Sharqia", "الشرقية"),
            new GovernorateName("Kafr El Sheikh", "كفر الشيخ"),
            new GovernorateName("Gharbia", "الغربية"),
            new GovernorateName("Menoufia", "المنوفية"),
            new GovernorateName("Beheira", "البحيرة"),
            new GovernorateName("Ismailia", "الإسماعيلية"),
            new GovernorateName("Beni Suef", "بني سويف"),
            new GovernorateName("Fayoum", "الفيوم"),
            new GovernorateName("Minya", "المنيا"),
            new GovernorateName("Assiut", "أسيوط"),
            new GovernorateName("Sohag", "سوهاج"),
            new GovernorateName("Luxor", "الأقصر"),
            new GovernorateName("Qena", "قنا"),
            new GovernorateName("Aswan", "أسوان"),
            new GovernorateName("Red Sea", "البحر الأحمر"),
            new GovernorateName("New Valley", "الوادي الجديد"),
            new GovernorateName("Matrouh", "مطروح"),
            new GovernorateName("North Sinai", "شمال سيناء"),
            new GovernorateName("South Sinai", "جنوب سيناء"));

    private final GovernorateRepository governorateRepository;

    private record GovernorateName(String english, String arabic) {

        private boolean isNameOf(Governorate governorate) {
            return english.equalsIgnoreCase(governorate.getNameEn()) || arabic.equals(governorate.getNameAr());
        }

        private Governorate toEntity() {
            Governorate governorate = new Governorate();
            governorate.setNameEn(english);
            governorate.setNameAr(arabic);
            return governorate;
        }
    }

    @Override
    public void run(String... args) {
        List<Governorate> existing = governorateRepository.findAll();
        governorateRepository.saveAll(GOVERNORATES.stream()
                .filter(name -> existing.stream().noneMatch(name::isNameOf))
                .map(GovernorateName::toEntity)
                .toList());
    }
}
