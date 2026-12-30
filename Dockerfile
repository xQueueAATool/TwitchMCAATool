# Multi-stage Docker build for 1.16.1 AA Twitch Extension Backend Service (EBS)
FROM mcr.microsoft.com/dotnet/sdk:9.0 AS build
WORKDIR /src

COPY shared/aa-1.16.1-data.json shared/
COPY ebs/ ebs/
RUN dotnet publish ebs/McAaEbs.csproj -c Release -o /app/publish

FROM mcr.microsoft.com/dotnet/aspnet:9.0 AS runtime
WORKDIR /app
COPY --from=build /app/publish .
COPY extension/ /app/extension/

ENV ASPNETCORE_ENVIRONMENT=Production
ENV PORT=8080
ENV TWITCH_ALLOW_LOCAL_DEV=false
EXPOSE 8080

ENTRYPOINT ["dotnet", "McAaEbs.dll"]
