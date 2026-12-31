package com.example.urban.mapper;

import com.example.urban.dto.AdminDto.TeamRequest;
import com.example.urban.dto.AdminDto.TeamResponse;
import com.example.urban.dto.UserDto.TeamSummaryResponse;
import com.example.urban.entity.MaintenanceTeam;
import org.springframework.stereotype.Component;

@Component
public class TeamMapper {

    /** Null when the user or the report has no team. */
    public TeamSummaryResponse toSummary(MaintenanceTeam team) {
        return team == null ? null : new TeamSummaryResponse(team.getId(), team.getName(), team.getIssueType());
    }

    public TeamResponse toResponse(MaintenanceTeam team, long membersCount, long activeTasks,
                                   Double averageRating, long ratingsCount) {
        return new TeamResponse(team.getId(), team.getName(), team.getIssueType(), team.getMemberRole(),
                membersCount, activeTasks, averageRating, ratingsCount);
    }

    public void applyRequest(MaintenanceTeam team, TeamRequest request) {
        team.setName(request.name().trim());
        team.setIssueType(request.issueType());
    }
}
