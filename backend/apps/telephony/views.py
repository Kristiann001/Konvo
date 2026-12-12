from rest_framework import generics, status
from rest_framework.response import Response
from rest_framework.views import APIView

from . import services
from .models import CallSession
from .serializers import CallSessionSerializer, InitiateCallSerializer


class InitiateCallView(APIView):
    def post(self, request):
        serializer = InitiateCallSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        try:
            session = services.initiate_call(request.user, serializer.validated_data["to"])
        except services.CallError as exc:
            return Response(
                {"error": {"code": exc.code, "message": exc.message}},
                status=exc.http_status,
            )
        body = CallSessionSerializer(session).data
        body["session_info"] = getattr(session, "_provider_session_info", {})
        return Response(body, status=status.HTTP_201_CREATED)


class CallListView(generics.ListAPIView):
    serializer_class = CallSessionSerializer

    def get_queryset(self):
        return CallSession.objects.filter(user=self.request.user)


class CallDetailView(generics.RetrieveAPIView):
    serializer_class = CallSessionSerializer

    def get_queryset(self):
        return CallSession.objects.filter(user=self.request.user)


class EndCallView(APIView):
    def post(self, request, pk):
        try:
            session = CallSession.objects.get(pk=pk, user=request.user)
        except CallSession.DoesNotExist:
            return Response(status=status.HTTP_404_NOT_FOUND)
        # Provider CDR is authoritative for billing; this only flags intent.
        if session.status in (CallSession.Status.INITIATED, CallSession.Status.ACTIVE):
            session.end_reason = session.end_reason or "user_hangup"
            session.save(update_fields=["end_reason"])
        return Response(CallSessionSerializer(session).data)
