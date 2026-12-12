from rest_framework import generics, serializers

from .models import User
from .serializers import UserSerializer


class MeUpdateSerializer(serializers.ModelSerializer):
    class Meta:
        model = User
        fields = ("name", "email")


class MeView(generics.RetrieveUpdateAPIView):
    serializer_class = UserSerializer
    http_method_names = ("get", "patch", "head", "options")

    def get_object(self):
        return self.request.user

    def get_serializer_class(self):
        if self.request.method == "PATCH":
            return MeUpdateSerializer
        return UserSerializer
