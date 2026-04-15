from django.urls import path

from calendar_api.views import LogView, SearchView

app_name = "calendar_api"

urlpatterns = [
    path("search/", SearchView.as_view(), name="search"),
    path("log/", LogView.as_view(), name="log"),
]
