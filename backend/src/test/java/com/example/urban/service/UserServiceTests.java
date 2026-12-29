package com.example.urban.service;

import com.example.urban.dto.UserDto.UpdateProfileRequest;
import com.example.urban.entity.User;
import com.example.urban.enums.UserRole;
import com.example.urban.repository.UserRepository;
import org.junit.jupiter.api.Test;
import org.springframework.web.server.ResponseStatusException;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

class UserServiceTests {

    @Test
    void profileCannotTakeAnotherAccountsEmail() {
        UserRepository users = mock(UserRepository.class);
        UserLookupService lookup = mock(UserLookupService.class);
        User user = new User();
        user.setId(5L);
        user.setRole(UserRole.CITIZEN);
        user.setEmail("mine@example.com");
        when(lookup.getActiveUser(5L)).thenReturn(user);
        when(users.existsByEmailIgnoreCaseAndIdNot("taken@example.com", 5L)).thenReturn(true);
        UserService service = new UserService(users, lookup, null, null, null, null);

        ResponseStatusException error = assertThrows(ResponseStatusException.class, () -> service.updateProfile(5L,
                new UpdateProfileRequest("Name", " taken@example.com ", "01000000000", 1)));

        assertEquals(409, error.getStatusCode().value());
        assertEquals("mine@example.com", user.getEmail());
    }
}
